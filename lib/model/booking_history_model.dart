import 'package:flutter/material.dart';

import 'booking_model.dart';
import 'technician_directory_profile.dart';

enum HistoryBookingStatus {
  upcoming,
  rescheduled,
  completed,
  cancelled,
  unknown;

  static HistoryBookingStatus fromBookingStatus(String status) =>
      switch (status.toLowerCase()) {
        'completed' => HistoryBookingStatus.completed,
        'cancelled' => HistoryBookingStatus.cancelled,
        'rescheduled' => HistoryBookingStatus.rescheduled,
        'pending' ||
        'assigned' ||
        'accepted' ||
        'confirmed' => HistoryBookingStatus.upcoming,
        _ => HistoryBookingStatus.unknown,
      };
}

class BookingHistoryModel {
  final String bookingId;
  final String customerName;
  final String customerRole;
  final String serviceTitle;
  final String serviceSubtitle;
  final String category;
  final String specialistName;
  final String specialistTitle;
  final double? specialistRating;
  final bool isVerifiedPro;
  final String? assignedTechnicianId;
  final String tagLabel;
  final Color tagColor;

  DateTime? date;
  String timeSlot;
  final String serviceAddress;
  final String accessNote;
  final double? estimatedTotalNpr;
  final String? paymentMethod;

  HistoryBookingStatus status;
  double? userRating;
  String? userReviewText;
  String? cancellationReason;
  String? rescheduleReason;
  DateTime? completedAt;

  String get statusLabel => status == HistoryBookingStatus.unknown
      ? 'STATUS UNAVAILABLE'
      : status.name.toUpperCase();

  BookingHistoryModel({
    required this.bookingId,
    required this.customerName,
    required this.customerRole,
    required this.serviceTitle,
    required this.serviceSubtitle,
    required this.category,
    required this.specialistName,
    required this.specialistTitle,
    required this.specialistRating,
    this.isVerifiedPro = false,
    this.assignedTechnicianId,
    required this.tagLabel,
    required this.tagColor,
    required this.date,
    required this.timeSlot,
    required this.serviceAddress,
    required this.accessNote,
    required this.estimatedTotalNpr,
    this.paymentMethod,
    required this.status,
    this.userRating,
    this.userReviewText,
    this.cancellationReason,
    this.rescheduleReason,
    this.completedAt,
  });

  factory BookingHistoryModel.fromBooking(
    BookingModel booking, {
    AssignedTechnicianProfile? technician,
    bool loadingTechnician = false,
  }) {
    final status = HistoryBookingStatus.fromBookingStatus(booking.status);
    final specialistName = loadingTechnician
        ? 'Loading technician profile...'
        : technician?.name ??
              (booking.assignedTechnicianId == null
                  ? 'Pending assignment'
                  : 'Technician profile unavailable');

    return BookingHistoryModel(
      bookingId: booking.id,
      customerName: booking.customerName.trim().isEmpty
          ? 'Customer details unavailable'
          : booking.customerName,
      customerRole: 'Customer',
      serviceTitle: booking.serviceTitle.trim().isEmpty
          ? 'Service details unavailable'
          : booking.serviceTitle,
      serviceSubtitle: booking.category.trim().isEmpty
          ? 'Category unavailable'
          : booking.category,
      category: booking.category.trim().isEmpty
          ? 'Category unavailable'
          : booking.category,
      specialistName: specialistName,
      specialistTitle: technician?.workType ?? '',
      specialistRating:
          technician == null ||
              technician.rating == null ||
              technician.rating! <= 0
          ? null
          : technician.rating,
      isVerifiedPro: technician?.isVerified ?? false,
      assignedTechnicianId: booking.assignedTechnicianId,
      tagLabel: !booking.hasEmergencyData
          ? 'Type unavailable'
          : booking.isEmergency
          ? 'Emergency'
          : 'Standard',
      tagColor: switch (booking.category.toLowerCase()) {
        'plumbing' => const Color(0xFF10B981),
        'hvac' || 'heating & ac' => const Color(0xFF0066FF),
        'electrical' => const Color(0xFF6366F1),
        _ => const Color(0xFF0066FF),
      },
      date: booking.appointmentDate,
      timeSlot: booking.appointmentTime,
      serviceAddress: booking.address,
      accessNote: booking.accessNotes,
      estimatedTotalNpr: booking.estimatedTotalNpr,
      status: status,
    );
  }
}
