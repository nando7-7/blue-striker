# Blue Striker

**Created by Nando**, with development assistance from ChatGPT.

This is the Blue Striker fork of **IONFALL**, a Godot 4.7.2 arena shooter by Lunavael Studios. The source project is licensed under MIT; its original `LICENSE` and third-party asset notices stay with this copy. This fork changes the app identity and is being prepared for Nando's game, Android APK tests, Windows builds, and a future item-code mailbox.

## Current base

- Godot project with Windows and Android ARM64 export presets.
- Touch controls and local play against bots.
- LAN multiplayer with a Windows headless server.
- Internet multiplayer through Epic Online Services (EOS). EOS credentials are not included, so online EOS play is unavailable until Blue Striker has its own configured product.
- The current dedicated-server guide covers LAN play. A self-hosted, internet-authoritative VPS service still needs network work.

## Open and run

Open this folder in Godot 4.7.2 or newer. The project starts in `core/boot.tscn`. Existing project documentation is under `docs/`; the original README is preserved at `docs/UPSTREAM_IONFALL_README.md` while its instructions are adapted.

## Android APK

The Android export preset targets ARM64 and writes `build/android/BlueStriker.apk`. The workflow `.github/workflows/blue-striker-android.yml` installs Godot's export template and Android SDK, exports a debug APK, then uploads it as a downloadable artifact. Push this project and its Git LFS assets to a GitHub repository you control, then open **Actions → Blue Striker Android APK → Run workflow**. The APK appears under that run's artifacts.

The code screen and mailbox are a local prototype; see `docs/REDEEM_CODES.md` for the demonstration code and the server work needed for public codes.

## Source and credits

- Blue Striker project direction: Nando.
- Development assistance: ChatGPT (OpenAI).
- Original game source and project license: IONFALL by Lunavael Studios, MIT; see `LICENSE`.
- Third-party assets retain their notices under `licenses/` and the original About credits.
