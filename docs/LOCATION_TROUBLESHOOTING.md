# Location / "My location" troubleshooting

## Chrome (web) – "Location unavailable"

Chrome allows geolocation only on **localhost** or **HTTPS**.

### Option 1: Run on localhost (simplest)

```bash
flutter run -d chrome
```

Use the URL it opens (e.g. `http://localhost:xxxxx`). Do **not** switch to `http://192.168.x.x:xxxx`.

When you tap **My location**, click **Allow** in Chrome’s permission prompt.

### Option 2: Run with HTTPS (for network testing)

If you need to test from a phone or another machine over the network:

1. **Install mkcert**  
   - Windows: `choco install mkcert`  
   - macOS: `brew install mkcert`  
   - Then: `mkcert -install`

2. **Run the script:**
   ```powershell
   .\tool\run_web_https.ps1
   ```
   (Or on macOS/Linux, create a similar script using the same Flutter flags.)

3. Open `https://localhost:8080` in Chrome. Geolocation will work.

### Fallbacks

- Use the **"Use Harare"** button to set pickup in Harare.
- **Tap the map** to set pickup or destination.
- **Type and search** in the From field for address suggestions.
