# Chokro — Smart Commute, Carpooling & Ride-Sharing App

**Chokro** is a cross-platform Flutter rider application tailored for Bangladesh (Dhaka & intercity routes), supporting **Carpooling**, **Ride Share**, and **Intercity** trips with real-time ride tracking, distance-based dynamic fare estimation, a bilingual (Bangla / English) Voice AI booking assistant, and built-in emergency SOS tools.

---

## Key Features

- **Minimal Home & Dedicated Booking Flow**:
  - Uber/Pathao-inspired **Home Screen** (`HomeScreen`) with a *"Where to?"* search entry, service cards, active ride banner, and 1-tap saved destinations.
  - Dedicated **Plan Your Ride** screen (`RideBookingScreen`) with pickup/dropoff inputs, map picker (`MapPickerScreen`), location swap, vehicle/pool/women-only selectors, and pre-submit fare confirmation.
- **Live Ride Request & Tracking**:
  - **Ride Request Screen** (`RideRequestScreen`) with an OpenStreetMap (`flutter_map`) route view, pulsing search indicator, estimated fare chip, real-time driver-acceptance listener, and **Cancel Request** option.
  - **Driver Info Card** (`DriverInfoCard`) displaying assigned driver details and a 1-tap **Call** action once matched/accepted.
- **Dynamic Fare Engine (`FareCalculator`)**:
  - Calculates BDT (`৳`) fares from road-adjusted distance using 5 core factors: **Base fare**, **Distance & Time** (Dhaka traffic-adjusted), **Dynamic Surge** (morning/evening rush & late night), **Vehicle Tier & Minimum Fare**, and **Tolls/Platform Fees**.
  - **Carpooling Discount**: Automatically prices carpooling at **80% of the actual fare** (Save 20%).
- **Bilingual Voice & Text AI (`Chokro Voice AI`)**:
  - Understands Bangla, English, and Banglish speech/text via `speech_to_text` + Gemini (`gemini-2.0-flash`) with a local rule-based fallback.
  - Verifies locations on OpenStreetMap/Nominatim, supports delayed scheduling (*"after 5 min"*) with live countdown (**Post Instantly** / **Cancel**), recalls saved trips for future calls, cancels active rides via voice/text, and **auto-learns** user vehicle preferences and spoken place aliases locally.
- **Real-Time Sync & Status Notifications**:
  - Supabase Realtime (`onPostgresChanges`) + polling fallbacks keep the active ride banner, **My Rides** history, **Completed Rides** count, and ride details synchronized without manual refreshes.
  - `RideNotificationService` triggers local system notifications (`flutter_local_notifications`) and foreground banners on status transitions.
- **Safety Center & Saved Addresses**:
  - **Emergency SOS** (`SafetyCenterScreen`) sends a pre-filled WhatsApp alert with a live GPS Google Maps link and defers auto-dialing until the user returns to the app.
  - **Saved Addresses** (`SavedAddressesScreen`) lets users set, pick on map, edit, or remove **Home**, **Office**, and custom **Other Places**.

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Framework** | Flutter (Dart SDK `^3.13.4`) |
| **State Management & Routing** | GetX (`get: ^4.7.3`) |
| **Backend & Realtime** | Supabase (`supabase_flutter: ^2.18.3`) |
| **Maps & Geocoding** | `flutter_map: ^8.4.0`, `latlong2: ^0.10.1`, `geolocator: ^14.1.2`, OpenStreetMap / Nominatim |
| **Voice & AI** | Google Gemini API, `speech_to_text: ^7.5.0`, `flutter_tts: ^4.2.5` |
| **Notifications** | `flutter_local_notifications: ^18.0.1` |
| **Local Secure Storage** | `flutter_secure_storage: ^11.2.0` |
| **Utilities** | `http: ^1.6.0`, `intl: ^0.20.3`, `flutter_dotenv: ^6.0.2`, `url_launcher: ^6.3.3` |

---

## Project Architecture

Chokro follows a **Feature-First Modular Architecture** paired with **GetX Controllers** and **Stateless/Reactive Services**:

```text
lib/
├── main.dart                          # App entry, dotenv, Supabase & notification init
├── core/
│   └── services/
│       ├── ride_notification_service.dart  # Realtime + local OS notifications
│       └── storage_service.dart            # Secure local cache (tokens, profile, saved places, AI memory)
└── feature/
    ├── splash/                        # Session restore & initial routing
    ├── auth/                          # OTP signup/login & AuthController
    ├── navigation/                    # BottomNavBar (Home, Rides, Profile)
    ├── home/
    │   ├── ai/                        # AiRideAgentController, Service & Widget (Voice/Text AI)
    │   ├── controller/                # HomeController (booking, realtime active ride) & LocationController
    │   ├── services/                  # FareCalculator (5-factor BDT pricing engine)
    │   ├── theme/                     # HomeColors palette
    │   ├── views/                     # HomeScreen, RideBookingScreen, RideRequestScreen, MapPickerScreen
    │   └── widget/                    # HomeHeader, ActiveRideBanner, RideForm, VehicleSelection, etc.
    ├── riders/
    │   ├── controller/                # RidesController (realtime ride history & completed count)
    │   ├── model/                     # RideRequest model
    │   ├── views/                     # RidesScreen & RideDetailScreen
    │   └── widget/                    # DriverInfoCard
    └── profile/
        └── views/                     # ProfileScreen, PersonalInformation, SavedAddresses, SafetyCenter, Help/Legal
```

### Data & Control Flow

```mermaid
flowchart TD
    UI["Feature Views (Home, Booking, Request, Rides, Profile)"] --> Ctrl["GetX Controllers (Home, Location, Rides, Auth, AI, Safety)"]
    Ctrl --> Services["Domain & Core Services (FareCalculator, RideNotificationService, StorageService)"]
    Ctrl --> Supabase["Supabase (Auth, Postgres ride_requests / users / safety_settings, Realtime)"]
    Ctrl --> Maps["OpenStreetMap / Nominatim (Tiles & Geocoding)"]
    Ctrl --> Gemini["Gemini API (Voice/Text Intent & Entity Extraction)"]
```

---

## Software Development Life Cycle (SDLC)

Chokro is developed using an **Iterative Agile SDLC** structured across six phases:

1. **Planning & Requirements Analysis**:
   - Define commuter pain points in Dhaka (carpooling cost savings, traffic-aware fares, bilingual voice booking, SOS safety) and map user flows for Ride Share, Carpooling, and Intercity.
2. **System Design & Architecture**:
   - Design Supabase relational tables (`users`, `ride_requests`, `safety_settings`) with Row-Level Security (RLS), feature-first Flutter modules, and local secure storage boundaries.
3. **Iterative Implementation**:
   - Build modular features in vertical slices: Auth/OTP → Map Picker & Ride Posting → Live Request Screen & Realtime Sync → Dynamic Fare Engine → Voice AI & Auto-Learning → Safety SOS & Profile.
4. **Verification & Testing**:
   - Static analysis (`flutter analyze`), widget/unit tests (`test/`), and end-to-end device testing across Bangla/English voice inputs, Supabase Realtime status transitions, and GPS/notification permissions.
5. **Deployment & Release**:
   - Configure platform manifests (`AndroidManifest.xml`, `Info.plist`), launcher icons (`mipmap-*`, `AppIcon.appiconset`), `.env` secrets, and signed release builds (`flutter build apk` / `flutter build ipa`).
6. **Monitoring & Maintenance**:
   - Monitor Supabase logs and Postgrest errors, tune Dhaka fare/surge parameters in `FareCalculator`, and refine AI STT/prompt rules based on real user transcripts.

---

## Getting Started

### 1. Prerequisites
- Flutter SDK (`^3.13.4` Dart constraint)
- Android Studio / Xcode with an emulator or physical device
- A Supabase project (`ride_requests`, `users`, `safety_settings` tables with Realtime enabled on `ride_requests`)

### 2. Environment Variables
Create a `.env` file in the project root:
```env
SUPABASE_ANON_KEY=your_supabase_anon_key
GEMINI_API_KEY=your_gemini_api_key
```

### 3. Install & Run
```bash
flutter pub get
flutter analyze
flutter run
```
