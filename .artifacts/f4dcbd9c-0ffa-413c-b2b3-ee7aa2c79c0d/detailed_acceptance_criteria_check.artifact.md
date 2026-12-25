# Detailed Acceptance Criteria Verification & Audit

This document provides a granular, criterion-by-criterion verification for key User Stories across the Fixio platform.

---

## 1. Authentication & User Profile (US-01 to US-04)

### US-01 / US-02: User Registration & Role Selection
- **AC-01.1**: User can register with a valid email and secure password.
  - *Verification*: `RegisterScreen` (`lib/view/authentication/register_screen.dart`) calls `AuthViewModel.registerUser`. **PASS**
- **AC-01.2**: User selects role ('Customer' or 'Technician').
  - *Verification*: Role selection dropdown/radio buttons persist role in `UserModel`. **PASS**
- **AC-01.3**: Profile document is automatically created in Firestore under `users/{uid}` with required keys (`uid`, `fullName`, `email`, `phone`, `role`).
  - *Verification*: `FirestoreService.saveUserData` stores user document securely. **PASS**

### US-03 / US-04: Profile Management & Updates
- **AC-02.1**: User can view profile details (name, email, phone, address).
  - *Verification*: `ProfileScreen` (`lib/view/profile/profile_screen.dart`) displays active user attributes. **PASS**
- **AC-02.2**: User can edit full name and phone number.
  - *Verification*: `_EditProfileDialog` invokes `AuthViewModel.updateProfile`, which updates Firestore via `FirestoreService.updateUserData`. **PASS**

---

## 2. Emergency SOS & Dispatch Workflow (US-14 to US-24)

### US-14 / US-15: Initiate Emergency SOS Request
- **AC-07.1**: Customer can initiate an emergency SOS request.
  - *Verification*: `EmergencySosScreen` (`lib/view/emergency/emergency_sos.dart`) collects category, description, and GPS coordinates. **PASS**
- **AC-07.2**: Request is created as an unassigned pending request with customer ownership.
  - *Verification*: `EmergencyFirestoreService.createEmergencyRequest` enforces `status == 'pending'` and `assignedTechnicianId == null`. **PASS**

### US-26: Escalate Delayed Request
- **AC-09.1**: Customer can escalate unresponsive or delayed requests.
  - *Verification*: `EscalateDelayedRequestScreen` (`lib/view/emergency/escalate_delayed_request_screen.dart`) allows selecting escalation reasons and resolution choices. **PASS**
- **AC-09.2**: Escalation is stored in Firestore and notifies supervisor queue.
  - *Verification*: `EmergencyFirestoreService.escalateEmergencyRequest` updates request status to `'escalated'` and creates a ticket in the `escalations` collection. **PASS**

### US-25: Rate Emergency Service & Tip
- **AC-08.1**: Customer can rate completed service from 1 to 5 stars.
  - *Verification*: `RateEmergencyServiceScreen` (`lib/view/rating/rate_emergency_service_screen.dart`) captures star rating and review notes. **PASS**
- **AC-08.2**: Compliments and tips are saved and linked to the technician and request.
  - *Verification*: `EmergencyFirestoreService.submitEmergencyRating` stores review data in `ratings` collection and updates emergency request status to `'completed'`. **PASS**

---

## 3. Technician Operations & Coverage (US-28 to US-33)

### US-30: Service Coverage & Travel Radius
- **AC-12.1**: Technician can set base location and travel radius (1 km to 100 km).
  - *Verification*: `SetServiceCoverageScreen` (`lib/view/technician/set_service_coverage_screen.dart`) validates coordinates and radius. **PASS**
- **AC-12.2**: Coverage data persists in Firestore `technicians/{uid}` with upsert fallback for new documents.
  - *Verification*: `TechnicianFirestoreService.updateServiceCoverage` handles document existence checks and merges coverage updates. **PASS**

### US-31: Working Hours & Availability
- **AC-13.1**: Technician can configure working hours per day.
  - *Verification*: `ManageWorkingHoursScreen` (`lib/view/technician/manage_working_hours_screen.dart`) saves working hours map. **PASS**
- **AC-13.2**: Online/offline availability toggle.
  - *Verification*: `isAvailable` boolean stored and updated in Firestore. **PASS**

---

## 4. Recommendation Algorithm & Booking History (US-17 & US-13)

### US-17: Multi-Factor Technician Recommendation
- **AC-05.1**: Ranks technicians based on Rating (40%), Distance (35%), Experience (15%), and Completed Jobs (10%).
  - *Verification*: `TechnicianRecommendationAlgorithm` (`lib/algorithms/technician_recommendation_algorithm.dart`) computes exact weighted scores and filters by travel radius. **PASS**

### US-13: Booking History
- **AC-06.1**: Customer can view historical completed or cancelled bookings.
  - *Verification*: `BookingHistoryScreen` (`lib/view/booking/booking_history_screen.dart`) filters customer bookings by status and renders past records in Profile. **PASS**
