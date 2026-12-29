import 'package:cloud_firestore/cloud_firestore.dart';

import '../model/service_problem_model.dart';

class ServiceProblemFirestoreService {
  final FirebaseFirestore _firestore;

  ServiceProblemFirestoreService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<List<ServiceProblem>> getActiveProblems(String serviceId) async {
    final snapshot = await _firestore
        .collection('service_problems')
        .where('serviceId', isEqualTo: serviceId)
        .get();
    final problems = snapshot.docs
        .where((document) => document.data()['isActive'] == true)
        .map((document) => ServiceProblem.fromMap(document.id, document.data()))
        .toList(growable: false);
    problems.sort((left, right) => left.name.compareTo(right.name));
    return problems;
  }

  Future<LabourEstimate?> getEstimate(ServiceProblem problem) async {
    final snapshot = await _firestore
        .collection('service_labour_rates')
        .doc('default')
        .get();
    final rates = snapshot.data()?['rates'];
    final serviceRate = rates is Map ? rates[problem.serviceId] : null;
    if (serviceRate is! Map) return null;

    final hourlyRate = serviceRate['hourlyLabourRatePaisa'];
    final travelFee = serviceRate['travelFeePaisa'];
    if (hourlyRate is! int ||
        travelFee is! int ||
        hourlyRate < 0 ||
        travelFee < 0) {
      return null;
    }
    return LabourEstimate.calculate(
      minLabourHours: problem.minLabourHours,
      maxLabourHours: problem.maxLabourHours,
      hourlyRatePaisa: hourlyRate,
      travelFeePaisa: travelFee,
    );
  }
}
