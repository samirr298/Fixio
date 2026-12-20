import 'dart:async';

import 'package:fixio/model/technician_directory_profile.dart';
import 'package:fixio/repository/technician_repository.dart';
import 'package:fixio/viewmodel/technician_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'loads and appends the next page using the active discovery filters',
    () async {
      final requests =
          <
            ({
              String? serviceId,
              double? latitude,
              double? longitude,
              String? cursor,
            })
          >[];
      final repository = _PagedTechnicianRepository(({
        String? serviceId,
        List<String>? technicianIds,
        double? latitude,
        double? longitude,
        int pageSize = 20,
        String? cursor,
      }) async {
        requests.add((
          serviceId: serviceId,
          latitude: latitude,
          longitude: longitude,
          cursor: cursor,
        ));
        return cursor == null
            ? TechnicianDirectoryPage(
                technicians: [_profile('tech-a', rating: 1, distance: 4)],
                nextCursor: 'cursor-1',
                hasMore: true,
              )
            : TechnicianDirectoryPage(
                technicians: [_profile('tech-b', rating: 5, distance: 0)],
                nextCursor: null,
                hasMore: false,
              );
      });
      final viewModel = TechnicianViewModel(technicianRepository: repository);
      addTearDown(viewModel.dispose);

      await viewModel.loadRecommendedTechnicians(
        serviceId: 'Plumbing',
        customerLatitude: 27.7,
        customerLongitude: 85.3,
      );
      await viewModel.loadMoreTechnicians();

      expect(viewModel.technicians.map((profile) => profile.technicianId), [
        'tech-b',
        'tech-a',
      ]);
      expect(viewModel.hasMoreTechnicians, isFalse);
      expect(requests, [
        (serviceId: 'plumbing', latitude: 27.7, longitude: 85.3, cursor: null),
        (
          serviceId: 'plumbing',
          latitude: 27.7,
          longitude: 85.3,
          cursor: 'cursor-1',
        ),
      ]);
    },
  );

  test(
    'nearby pages re-sort loaded results with a stable ID tie-breaker',
    () async {
      final repository = _PagedTechnicianRepository(({
        String? serviceId,
        List<String>? technicianIds,
        double? latitude,
        double? longitude,
        int pageSize = 20,
        String? cursor,
      }) async {
        return TechnicianDirectoryPage(
          technicians: cursor == null
              ? [_profile('tech-z'), _profile('tech-a')]
              : [_profile('tech-m')],
          nextCursor: cursor == null ? 'cursor-1' : null,
          hasMore: cursor == null,
        );
      });
      final viewModel = TechnicianViewModel(technicianRepository: repository);
      addTearDown(viewModel.dispose);

      await viewModel.loadRecommendedTechnicians(
        serviceId: 'plumbing',
        customerLatitude: 27.7,
        customerLongitude: 85.3,
      );
      expect(viewModel.technicians.map((profile) => profile.technicianId), [
        'tech-a',
        'tech-z',
      ]);

      await viewModel.loadMoreTechnicians();
      expect(viewModel.technicians.map((profile) => profile.technicianId), [
        'tech-a',
        'tech-m',
        'tech-z',
      ]);
    },
  );

  test(
    'preserves existing results and exposes a failed additional page',
    () async {
      final repository = _PagedTechnicianRepository(({
        String? serviceId,
        List<String>? technicianIds,
        double? latitude,
        double? longitude,
        int pageSize = 20,
        String? cursor,
      }) async {
        if (cursor != null) throw StateError('Functions unavailable');
        return TechnicianDirectoryPage(
          technicians: [_profile('tech-a')],
          nextCursor: 'cursor-1',
          hasMore: true,
        );
      });
      final viewModel = TechnicianViewModel(technicianRepository: repository);
      addTearDown(viewModel.dispose);

      await viewModel.loadTechnicians();
      await viewModel.loadMoreTechnicians();

      expect(viewModel.technicians.map((profile) => profile.technicianId), [
        'tech-a',
      ]);
      expect(viewModel.hasMoreTechnicians, isTrue);
      expect(viewModel.isLoadingMoreTechnicians, isFalse);
      expect(viewModel.loadMoreError, isNotNull);
    },
  );

  test('exposes loading while an additional page request is pending', () async {
    final nextPage = Completer<TechnicianDirectoryPage>();
    final repository = _PagedTechnicianRepository(({
      String? serviceId,
      List<String>? technicianIds,
      double? latitude,
      double? longitude,
      int pageSize = 20,
      String? cursor,
    }) async {
      if (cursor == null) {
        return TechnicianDirectoryPage(
          technicians: [_profile('tech-a')],
          nextCursor: 'cursor-1',
          hasMore: true,
        );
      }
      return nextPage.future;
    });
    final viewModel = TechnicianViewModel(technicianRepository: repository);
    addTearDown(viewModel.dispose);

    await viewModel.loadTechnicians();
    final request = viewModel.loadMoreTechnicians();
    expect(viewModel.isLoadingMoreTechnicians, isTrue);

    nextPage.complete(
      const TechnicianDirectoryPage(
        technicians: [],
        nextCursor: null,
        hasMore: false,
      ),
    );
    await request;
    expect(viewModel.isLoadingMoreTechnicians, isFalse);
  });
}

TechnicianDirectoryProfile _profile(
  String id, {
  double rating = 4,
  double distance = 1,
}) => TechnicianDirectoryProfile(
  technicianId: id,
  name: id,
  serviceIds: const ['plumbing'],
  workType: null,
  verificationStatus: 'approved',
  isAvailable: true,
  rating: rating,
  reviewCount: 1,
  experienceYears: 2,
  completedJobs: 10,
  distanceKm: distance,
);

class _PagedTechnicianRepository implements TechnicianRepository {
  const _PagedTechnicianRepository(this.onDiscovery);

  final Future<TechnicianDirectoryPage> Function({
    String? serviceId,
    List<String>? technicianIds,
    double? latitude,
    double? longitude,
    int pageSize,
    String? cursor,
  })
  onDiscovery;

  @override
  Future<TechnicianDirectoryPage> discoverTechnicians({
    String? serviceId,
    List<String>? technicianIds,
    double? latitude,
    double? longitude,
    int pageSize = 20,
    String? cursor,
  }) => onDiscovery(
    serviceId: serviceId,
    technicianIds: technicianIds,
    latitude: latitude,
    longitude: longitude,
    pageSize: pageSize,
    cursor: cursor,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
