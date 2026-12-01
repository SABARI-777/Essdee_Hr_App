"""Admin setup of mock data on the LOCAL dev site (safe to run again).

Run from the bench sites folder:
    cd ~/pilot/benches/dev16/sites
    ../env/bin/python <path to essdee_hr>/tool/seed/seed_setup.py

Creates users + employees with roles, approvers, a holiday list, leave
allocations and API keys, then writes the dev logins (00000, 00001, ...)
into dev_config.json in the app folder (git-ignored).
"""

import json
from pathlib import Path

import frappe

SITE = "essdeehr16.local"
COMPANY = "Essdee"
DEPARTMENT = "Production - E"
HOLIDAY_LIST = "Essdee 2026"
SHIFT = "General Shift"  # Permission Application checks times against the shift
CONFIG = Path(__file__).resolve().parents[2] / "dev_config.json"

# dev mobile -> (name, real mobile, extra roles, approver dev mobile)
# 00000 is the existing employee HR-EMP-00001 "sabari".
PEOPLE = {
	"00001": ("SAKTHI KUMAR P", "9000000001", ["Leave Approver"], None),
	"00000": ("sabari", "9876543210", ["Leave Approver"], "00001"),
	"00002": ("PRIYA", "9000000002", [], "00001"),
	"00003": ("ARUN", "9000000003", [], "00000"),
	"00004": ("DIVYA", "9000000004", ["HR User", "HR Manager"], "00001"),
}
HOLIDAYS = [
	("2026-10-02", "Gandhi Jayanti"),
	("2026-10-19", "Ayudha Pooja"),
	("2026-11-08", "Deepavali"),
	("2026-12-25", "Christmas"),
]
ALLOCATIONS = {"Casual Leave": 12, "Sick Leave": 6, "Privilege Leave": 15}


def user_id(mobile):
	"""Same user id login_user creates for a mobile number."""
	return f"emp+{mobile}@essdee.fit"


def ensure_user(name, mobile, roles):
	uid = user_id(mobile)
	if not frappe.db.exists("User", uid):
		frappe.get_doc({
			"doctype": "User", "email": uid, "first_name": name, "mobile_no": mobile,
			"enabled": 1, "send_welcome_email": 0,
		}).insert(ignore_permissions=True)
	user = frappe.get_doc("User", uid)
	user.add_roles("Employee", *roles)
	return user


def ensure_employee(name, mobile):
	existing = frappe.db.get_value("Employee", {"cell_number": mobile})
	if existing:
		return frappe.get_doc("Employee", existing)
	template = frappe.get_doc("Employee", "HR-EMP-00001")
	employee = frappe.copy_doc(template)
	employee.update({"first_name": name, "last_name": "", "employee_name": name, "cell_number": mobile,
		"user_id": None, "date_of_joining": "2026-06-01", "image": None,
		# tree position of the template must not be copied (nested set)
		"lft": None, "rgt": None, "old_parent": None, "reports_to": None, "leave_approver": None})
	employee.insert(ignore_permissions=True)
	return employee


def ensure_holiday_list():
	if not frappe.db.exists("Holiday List", HOLIDAY_LIST):
		holiday_list = frappe.get_doc({"doctype": "Holiday List", "holiday_list_name": HOLIDAY_LIST,
			"from_date": "2026-01-01", "to_date": "2026-12-31", "weekly_off": "Sunday"})
		holiday_list.get_weekly_off_dates()
		weekly_offs = {str(row.holiday_date) for row in holiday_list.holidays}
		for date, description in HOLIDAYS:
			if date not in weekly_offs:  # e.g. Deepavali 2026 is a Sunday
				holiday_list.append("holidays", {"holiday_date": date, "description": description})
		holiday_list.insert(ignore_permissions=True)
	frappe.db.set_value("Company", COMPANY, "default_holiday_list", HOLIDAY_LIST)


def ensure_shift():
	if not frappe.db.exists("Shift Type", SHIFT):
		frappe.get_doc({"doctype": "Shift Type", "name": SHIFT, "__newname": SHIFT,
			"start_time": "09:00:00", "end_time": "18:00:00", "holiday_list": HOLIDAY_LIST}).insert(ignore_permissions=True)


def ensure_department_approver(uid):
	department = frappe.get_doc("Department", DEPARTMENT)
	if uid not in [row.approver for row in department.leave_approvers]:
		department.append("leave_approvers", {"approver": uid})
		department.save(ignore_permissions=True)


def ensure_allocations(employee):
	for leave_type, days in ALLOCATIONS.items():
		if frappe.db.exists("Leave Allocation", {"employee": employee, "leave_type": leave_type, "docstatus": 1}):
			continue
		frappe.get_doc({"doctype": "Leave Allocation", "employee": employee, "leave_type": leave_type,
			"from_date": "2026-01-01", "to_date": "2026-12-31", "new_leaves_allocated": days}).submit()


def api_token(uid):
	user = frappe.get_doc("User", uid)  # fresh: saving the Employee updates the User
	if not user.api_key:
		user.api_key = frappe.generate_hash(length=15)
		user.api_secret = frappe.generate_hash(length=15)
		user.save(ignore_permissions=True)
	return f"{user.api_key}:{user.get_password('api_secret')}"


def main():
	ensure_holiday_list()
	ensure_shift()
	employees, tokens = {}, {}
	for dev_mobile, (name, mobile, roles, _) in PEOPLE.items():
		user = ensure_user(name, mobile, roles)
		employee = ensure_employee(name, mobile)
		employee.user_id = user.name
		# Like essdee_attendance.api.make_current_login (db.set_value): no User
		# Permission, otherwise HR / approvers can't touch other employees' docs.
		employee.create_user_permission = 0
		employee.holiday_list = HOLIDAY_LIST
		employee.default_shift = SHIFT
		employee.save(ignore_permissions=True)
		employees[dev_mobile] = employee
		tokens[dev_mobile] = api_token(user.name)
		if "Leave Approver" in roles:
			ensure_department_approver(user.name)
	for dev_mobile, (_, _, _, approver) in PEOPLE.items():
		if approver:
			employee = employees[dev_mobile]
			employee.reports_to = employees[approver].name
			employee.leave_approver = employees[approver].user_id
			employee.save(ignore_permissions=True)
		ensure_allocations(employees[dev_mobile].name)
	frappe.db.commit()

	config = json.loads(CONFIG.read_text())
	config.pop("API_TOKEN", None)
	config["DEV_USERS"] = ";".join(f"{mobile}={token}" for mobile, token in tokens.items())
	CONFIG.write_text(json.dumps(config, indent=2))
	for dev_mobile, employee in employees.items():
		print(dev_mobile, employee.name, employee.employee_name, PEOPLE[dev_mobile][2] or ["Employee"])


if __name__ == "__main__":
	frappe.init(site=SITE, sites_path=".")
	frappe.connect()
	frappe.set_user("Administrator")
	try:
		main()
	finally:
		frappe.destroy()
