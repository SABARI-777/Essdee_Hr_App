"""Mock HR activity on the LOCAL dev site, done over HTTP as each role.

Every step uses that user's own API key and the same endpoints the Flutter
app calls, so it also proves the role permissions work:
  HR (00004)        -> Attendance, Employee Checkin, evaluation forms
  Employees         -> raise Leave / Permission / Miss Punch / Comp Off
  Approvers (00001, 00000) -> approve or reject some of them

Run after seed_setup.py (any Python with `requests`):
    cd ~/pilot/benches/dev/Frontend/essdee_hr
    ../../env/bin/python tool/seed/role_flows.py
"""

import json
import random
from datetime import date, timedelta
from pathlib import Path

import requests

CONFIG = json.loads((Path(__file__).resolve().parents[2] / "dev_config.json").read_text())
TOKENS = dict(pair.split("=", 1) for pair in CONFIG["DEV_USERS"].split(";"))
EMPLOYEES = {"00000": "HR-EMP-00001", "00001": "HR-EMP-00002", "00002": "HR-EMP-00003",
	"00003": "HR-EMP-00004", "00004": "HR-EMP-00005"}
APPROVER_OF = {"00000": "00001", "00002": "00001", "00003": "00000", "00004": "00001"}
HOLIDAYS = {date(2026, 10, 2), date(2026, 10, 19), date(2026, 12, 25)}
TODAY = date(2026, 11, 23)
TOPICS = [
	("Result Ownership", "Achieves set goals and takes accountability for results."),
	("People Management & Coaching", "Develops team members, gives feedback, and encourages growth."),
	("Decision Making & Problem Solving", "Uses data and sound judgment to resolve challenges."),
	("Innovation & Improvement", "Suggests new ideas and implements better methods."),
	("Communication & Collaboration", "Shares clear updates and coordinates across teams."),
	("Attendance & Reliability", "Maintains punctuality and dependability."),
	("Discipline & Behaviour", "Follows policies and maintains professional conduct."),
	("Integrity", "Demonstrates honesty, transparency, and ethical responsibility."),
	("Work Quality", "Produces accurate, reliable work that meets expected standards."),
]


class Api:
	"""One logged-in user (API key), like the app's ApiClient."""

	def __init__(self, dev_mobile):
		self.session = requests.Session()
		self.session.headers.update({"Host": CONFIG["SITE_NAME"], "Accept": "application/json",
			"Authorization": f"token {TOKENS[dev_mobile]}"})
		self.base = CONFIG["API_BASE_URL"]
		self.user = self.call("GET", "/api/method/frappe.auth.get_logged_user")

	def call(self, method, path, **kwargs):
		response = self.session.request(method, self.base + path, timeout=60, **kwargs)
		body = response.json() if response.content else {}
		if not response.ok:
			messages = body.get("_server_messages") or body.get("exception") or response.text[:200]
			raise RuntimeError(f"{response.status_code} {method} {path}: {messages}")
		return body.get("message", body.get("data"))

	def exists(self, doctype, filters):
		return self.call("GET", f"/api/resource/{doctype}",
			params={"filters": json.dumps(filters), "limit_page_length": 1})

	def insert(self, doctype, doc):
		return self.call("POST", f"/api/resource/{doctype}", json=doc)


def hr_attendance(hr):
	"""Sept 1 .. yesterday for everyone: mostly Present, some Half Day / Absent."""
	if hr.exists("Attendance", [["attendance_date", "=", "2026-09-01"]]):
		return "already there"
	rng = random.Random(7)
	count = 0
	for employee in EMPLOYEES.values():
		day = date(2026, 9, 1)
		while day < TODAY:
			if day.weekday() != 6 and day not in HOLIDAYS:
				roll = rng.random()
				status = "Absent" if roll < 0.05 else "Half Day" if roll < 0.12 else "Present"
				doc = {"employee": employee, "attendance_date": str(day), "status": status, "docstatus": 1}
				if status != "Absent":
					start = f"{day} 09:{rng.randint(0, 25):02d}:00"
					end = f"{day} 13:{rng.randint(5, 30):02d}:00" if status == "Half Day" else \
						f"{day} {17 if day.weekday() == 5 else 18}:{rng.randint(0, 20):02d}:00"
					doc.update({"in_time": start, "out_time": end})
				hr.insert("Attendance", doc)
				count += 1
			day += timedelta(days=1)
	return f"{count} submitted"


def hr_checkins(hr):
	if hr.exists("Employee Checkin", [["time", ">=", f"{TODAY} 00:00:00"]]):
		return "already there"
	for index, employee in enumerate(EMPLOYEES.values()):
		hr.insert("Employee Checkin", {"employee": employee, "log_type": "IN",
			"time": f"{TODAY} 09:0{index}:00"})
	return f"{len(EMPLOYEES)} created"


def hr_evaluations(hr):
	if hr.exists("Essdee Employee Evaluation", []):
		return "already there"
	for employee in EMPLOYEES.values():
		hr.insert("Essdee Employee Evaluation", {"employee": employee, "assigned_person": employee,
			"essdee_employee_evaluation_criterias": [
				{"criteria": title, "description": description} for title, description in TOPICS]})
	return f"{len(EMPLOYEES)} forms assigned"


# (who, doctype, fields, decision by approver or None = stays pending)
REQUESTS = [
	("00002", "Leave Application", {"leave_type": "Casual Leave", "from_date": "2026-11-26",
		"to_date": "2026-11-27", "description": "Family function."}, "Approved"),
	("00002", "Essdee Permission Application", {"permission_type": "Personal Permission",
		"start_date": "2026-11-24", "end_date": "2026-11-24", "start_time": "10:00:00",
		"end_time": "11:00:00", "purpose": "Bank work."}, "Rejected"),
	("00002", "Essdee Punch Request", {"date_of_miss_punch": "2026-11-20", "punch_time": "18:05:00",
		"missed_time": "Out Time", "reason": "Forgot to punch out."}, None),
	("00002", "Essdee Compensatory Request", {"worked_date": "2026-11-15", "compensation_date": "2026-11-30",
		"start_time": "09:00:00", "end_time": "18:00:00", "reason": "Worked on Sunday for dispatch."}, None),
	("00003", "Leave Application", {"leave_type": "Sick Leave", "from_date": "2026-11-25",
		"to_date": "2026-11-25", "description": "Fever."}, None),
	("00003", "Essdee Permission Application", {"permission_type": "On Duty",
		"start_date": "2026-11-24", "end_date": "2026-11-24", "start_time": "14:00:00",
		"end_time": "16:00:00", "purpose": "Supplier visit."}, None),
	("00003", "Essdee Punch Request", {"date_of_miss_punch": "2026-11-19", "punch_time": "09:10:00",
		"missed_time": "In Time", "reason": "Biometric not working."}, "Approved"),
	("00003", "Essdee Compensatory Request", {"worked_date": "2026-11-08", "compensation_date": "2026-11-28",
		"start_time": "09:00:00", "end_time": "13:00:00", "reason": "Deepavali stock count."}, "Rejected"),
	("00000", "Leave Application", {"leave_type": "Casual Leave", "from_date": "2026-12-01",
		"to_date": "2026-12-02", "description": "Exam preparation."}, "Approved"),
	("00000", "Essdee Punch Request", {"date_of_miss_punch": "2026-11-18", "punch_time": "18:02:00",
		"missed_time": "Out Time", "reason": "Forgot to punch out."}, "Rejected"),
	("00000", "Essdee Permission Application", {"permission_type": "Personal Permission",
		"start_date": "2026-11-27", "end_date": "2026-11-27", "start_time": "16:00:00",
		"end_time": "17:00:00", "purpose": "Hospital visit."}, None),
	("00004", "Leave Application", {"leave_type": "Privilege Leave", "from_date": "2026-12-07",
		"to_date": "2026-12-09", "description": "Native place trip."}, None),
]
APPROVER_FIELD = {"Leave Application": "leave_approver", "Essdee Permission Application": "permission_approver",
	"Essdee Punch Request": "punch_approver", "Essdee Compensatory Request": "compensatory_approver"}


def raise_and_review(apis):
	for who, doctype, fields, decision in REQUESTS:
		api = apis[who]
		approver = apis[APPROVER_OF[who]]
		date_field = next(k for k in fields if "date" in k)
		found = api.exists(doctype, [["employee", "=", EMPLOYEES[who]], [date_field, "=", fields[date_field]]])
		if found:
			print(f"  {who} {doctype} {fields[date_field]}: already there")
			continue
		doc = api.insert(doctype, {"employee": EMPLOYEES[who], APPROVER_FIELD[doctype]: approver.user,
			"posting_date": str(TODAY), **fields})
		result = "pending"
		if decision in ("Approved", "Rejected"):
			if doctype in ("Leave Application", "Essdee Permission Application"):
				approver.call("POST", "/api/method/essdee_attendance.api.approve_reject_permDoc",
					data={"doctype": doctype, "docname": doc["name"], "status": decision})
			else:
				approver.call("PUT", f"/api/resource/{doctype}/{doc['name']}",
					json={"status": decision, "docstatus": 1})
			result = f"{decision.lower()} by {approver.user}"
		print(f"  {who} {doctype} {doc['name']}: {result}")


def main():
	apis = {mobile: Api(mobile) for mobile in TOKENS}
	hr = apis["00004"]
	print("HR attendance:", hr_attendance(hr))
	print("HR checkins:", hr_checkins(hr))
	print("HR evaluations:", hr_evaluations(hr))
	print("Requests:")
	raise_and_review(apis)


if __name__ == "__main__":
	main()
