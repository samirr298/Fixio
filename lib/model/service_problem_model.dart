class ServiceProblem {
  final String id;
  final String serviceId;
  final String name;
  final double minLabourHours;
  final double maxLabourHours;

  const ServiceProblem({
    required this.id,
    required this.serviceId,
    required this.name,
    required this.minLabourHours,
    required this.maxLabourHours,
  });

  factory ServiceProblem.fromMap(String id, Map<String, dynamic> data) {
    final minimum = data['minLabourHours'];
    final maximum = data['maxLabourHours'];
    if (data['serviceId'] is! String ||
        data['name'] is! String ||
        minimum is! num ||
        maximum is! num) {
      throw const FormatException('The service problem record is invalid.');
    }
    return ServiceProblem(
      id: id,
      serviceId: data['serviceId'] as String,
      name: data['name'] as String,
      minLabourHours: minimum.toDouble(),
      maxLabourHours: maximum.toDouble(),
    );
  }
}

class LabourEstimate {
  final int minimumPaisa;
  final int maximumPaisa;

  const LabourEstimate({
    required this.minimumPaisa,
    required this.maximumPaisa,
  });

  static LabourEstimate calculate({
    required double minLabourHours,
    required double maxLabourHours,
    required int hourlyRatePaisa,
    required int travelFeePaisa,
  }) {
    if (!minLabourHours.isFinite ||
        !maxLabourHours.isFinite ||
        minLabourHours <= 0 ||
        maxLabourHours < minLabourHours ||
        hourlyRatePaisa < 0 ||
        travelFeePaisa < 0) {
      throw ArgumentError('The labour pricing configuration is invalid.');
    }
    final minimum = (minLabourHours * hourlyRatePaisa).round() + travelFeePaisa;
    final maximum = (maxLabourHours * hourlyRatePaisa).round() + travelFeePaisa;
    if (minimum < 0 || maximum < minimum) {
      throw RangeError('The labour estimate exceeds the valid price range.');
    }
    return LabourEstimate(minimumPaisa: minimum, maximumPaisa: maximum);
  }

  double get minimumNpr => minimumPaisa / 100;
  double get maximumNpr => maximumPaisa / 100;
}
