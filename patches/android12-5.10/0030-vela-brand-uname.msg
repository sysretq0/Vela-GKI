scripts: setlocalversion: add Vela-GKI suffix only on tagged release builds

Only append -Vela-GKI to the kernel release string when the build
environment sets VELA_GKI_RELEASE=1, which the release workflow does for
v* tag builds. Manual workflow dispatches and local builds keep the stock
android12-5.10 release string.
