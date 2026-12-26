# Pricing rule configuration

Fixio pricing is calculated by the trusted API in integer paisa and returned in
NPR. Configure a single Firestore document at `pricing_rules/default` using an
authorized Firebase Console account or another trusted Admin SDK process.
The mobile client cannot read or write this collection; there is no client-side
pricing editor.

The document is inactive unless `enabled` is `true`. Optional `effectiveFrom`
and `effectiveUntil` values are Firestore timestamps; rules apply from the
first timestamp up to, but not including, the second. There is no default
surcharge. Without an active rule document, estimates use the technician's
configured service rate, call-out fee, or hourly rate where available.

Supported fields:

| Field | Meaning |
| --- | --- |
| `services.<canonicalServiceId>.baseServiceFeePaisa` | Fallback base when the technician has no configured service rate. |
| `services.<canonicalServiceId>.estimatedDurationMinutes` | Configured duration used for duration pricing or hourly estimates. |
| `services.<canonicalServiceId>.durationFeePaisaPerHour` | Additional duration component, rounded up to a whole hour. |
| `travelFeePaisaPerKm` | Rate applied to the straight-line distance from customer to technician. The snapshot labels this as approximate. |
| `urgencySurchargesPaisa.<level>` | Surcharge for a configured urgency level (emergency dispatch uses `emergency`). |
| `emergencySurchargePaisa` | Emergency fallback when no `urgencySurchargesPaisa.emergency` is configured. |
| `nightTime.start`, `nightTime.end` | Local `HH:mm` bounds in `Asia/Kathmandu`; the window may cross midnight. |
| `nightTime.surchargePaisa` | Night-time surcharge, used only with valid configured bounds. |
| `weekendSurchargePaisa` | Optional surcharge for Saturday and Sunday in Nepal time. |
| `holidayDateKeys`, `holidaySurchargePaisa` | Optional list of `YYYY-MM-DD` Nepal-local holidays and their surcharge. |
| `maximumSurchargePaisa` | Optional cap shared proportionally across urgency, night, weekend, and holiday surcharges. |
| `minimumEstimatedPricePaisa`, `maximumEstimatedPricePaisa` | Optional total-estimate bounds; any adjustment is shown in the breakdown. |

All `*Paisa` fields must be non-negative safe integers. A malformed active
configuration fails the trusted calculation instead of silently applying an
unintended price. Technician service rates and call-out/hourly fees are legacy
NPR values and are converted to paisa at the calculation boundary. A customer
budget is informational and never changes the estimate. Additional charges
are stored as integer paisa and remain separate until the customer approves
them. Charge requests, customer decisions, and technician cancellations are
written through authenticated API transactions; the mobile client has
read-only access to charge records. Job completion is rejected while a charge
is awaiting a decision. Approved charges are included in the final payable
amount, with legacy NPR records converted at the payment boundary.
The API endpoints are `POST /api/additional-charges/request`,
`POST /api/additional-charges/respond`, and
`POST /api/additional-charges/cancel`. New charge documents contain
`labourCostPaisa`, `materialCostPaisa`, `otherCostPaisa`,
`totalAmountPaisa`, and the trusted `originalBookingAmountPaisa`; the legacy
NPR fields are read only for existing records.

The API saves a pricing snapshot when a regular booking is accepted and when
an emergency technician is assigned. Existing bookings without snapshots keep
their historical estimate; they are not repriced by a later configuration
change. Current estimates do not include platform fees, holiday charges, or
other factors unless their corresponding rules are explicitly configured.
After the technician submits completion and the customer confirms it, the
trusted payment record sums the saved base amount and customer-approved
additional charges in paisa, while retaining NPR decimal fields for existing
readers. The record remains `pending`; completion confirmation is not a payment
confirmation.

Before submitting an SOS, the app calls the authenticated
`POST /api/emergency/quote` endpoint. It returns an NPR estimate range only
when every currently eligible technician has configured pricing. The estimate
includes a component-by-component range and uses approximate straight-line
travel distance. Quotes expire after 24 hours and are consumed by the first
emergency request that uses them. If the selected technician's trusted price is
outside the quoted range, dispatch pauses in
`pending_price_confirmation`; the customer must accept or decline the proposed
price through `POST /api/emergency/price-confirmation`. Acceptance rechecks the
technician, quote, and current price transactionally before assigning the
request. Declining excludes that technician and resumes dispatch. The accepted
pricing snapshot is stored on the request and is not recalculated later.

Pricing quote documents temporarily contain the customer's ID and emergency
coordinates. Firestore does not delete documents merely because `expiresAt`
has passed; enable TTL for the `pricing_quotes.expiresAt` field in the target
Firebase project to remove expired quote records automatically.

```powershell
gcloud firestore fields ttls update expiresAt --collection-group=pricing_quotes --database="(default)" --enable-ttl --project=fixio-99000
```

Deploy the rules with:

```powershell
firebase deploy --only firestore:rules
```

Deploy the API using the repository's existing backend release workflow after
reviewing the target Firebase project and API environment. Do not place Admin
SDK credentials or pricing-rule write credentials in the Flutter app.
