import '../../models/evaluation.dart';
import '../core/sample_data.dart';

/// The self evaluation form assigned to the logged-in employee.
abstract interface class EvaluationService {
  Future<Evaluation> fetchEvaluation();

  Future<void> saveEvaluation(Evaluation evaluation);

  void clearSession();
}

class SampleEvaluationService implements EvaluationService {
  final SampleData data;

  SampleEvaluationService(this.data);

  @override
  void clearSession() {}

  @override
  Future<Evaluation> fetchEvaluation() async {
    await Future.delayed(SampleData.fakeDelay);
    return data.evaluation;
  }

  @override
  Future<void> saveEvaluation(Evaluation evaluation) async {
    await Future.delayed(SampleData.fakeDelay);
    data.evaluation = evaluation;
    await data.save();
  }
}
