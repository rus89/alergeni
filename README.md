# Udahni — pollen in Serbia

Udahni helps people sensitive to pollen check measurements from monitoring stations across Serbia. The app is in Serbian and shows daily concentrations, measurement dates and weekly summaries.

**Which allergens were measured at my nearest station, and when?** Choose a station or find the nearest one with your location, then save the allergens you want to follow.

[Get Udahni on Google Play](https://play.google.com/store/apps/details?id=com.serbiaOpenData.udahni) · [Serbia Open Data apps](https://rus89.github.io/serbia-open-data-website/)

## What you can do

- Read the selected station's latest available measurements and weekly summary.
- Find stations on the map or through station search.
- Save your allergens and see their measured concentrations on the overview.
- Reopen a saved daily reading when a refresh fails, with its measurement date visible.

## Data and its limits

Measurements and weekly summaries come from the Serbian Environmental Protection Agency (SEPA), through the [pollen API listed on data.gov.rs](https://data.gov.rs/sr/datasets/polen-api/). The app fetches data when it runs and saves the latest available daily reading locally.

Read the measurement date before using a value. Reporting can lag, and the app may show older measurements, including previous years when recent data is unavailable. A missing reading is different from a measured zero. Station measurements describe that station, rather than your exact location.

The published API uses HTTP at `77.46.150.200`. Android allows cleartext requests only to this API host. Udahni is an independent project, unaffiliated with government bodies. Its readings are informational and do not replace medical advice.

## Run and contribute

Use Flutter with Dart 3.10.7 or later and a connected device or emulator. Android is available on Google Play, and the repository also includes an iOS target. No API key or environment file is needed.

```sh
git clone https://github.com/rus89/alergeni.git
cd alergeni
flutter pub get
flutter run
```

Before committing, follow [AGENTS.md](AGENTS.md) for branch checks and Git hook setup. The hook runs `flutter analyze --no-pub` and `flutter test --no-pub`.

The app uses MVVM with Provider. [`lib/core/`](lib/core/) holds configuration and shared helpers, [`lib/data/`](lib/data/) contains API access, models and repositories, and [`lib/presentation/`](lib/presentation/) contains ViewModels, screens and widgets. ViewModels call repositories directly.

See the [release checklist](docs/play_store.md) for Android builds and publishing, the [screenshot pipeline](AGENTS.md#screenshot-pipeline) for captures, and the [shared app conventions](https://github.com/rus89/serbia-open-data-website#keeping-the-apps-in-sync) for navigation, About and freshness labels.

Report a bug through [GitHub issues](https://github.com/rus89/alergeni/issues) or [email support](mailto:serbiaopendataapps@gmail.com). Include the station, measurement date and what you expected to see. The publisher's [privacy policy](https://rus89.github.io/serbia-open-data-website/privacy.html) is also available from the app.
