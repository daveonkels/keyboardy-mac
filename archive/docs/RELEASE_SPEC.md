# Release Specification: Keyboardy

**Version**: 1.0.0
**Last Updated**: 2026-02-20
**Release Manager**: Release Manager AI
**Platform**: macOS 14.0 (Sonoma)+
**Distribution**: Direct download (DMG) -- NOT Mac App Store for v1.0
**Target Release Date**: TBD (8-week development cycle from start)

---

## 0. Quick Start Checklist

For the impatient release manager:

**Week -3: Preparation**
- [ ] All P0 features implemented (Shortcut Sniffer, Behavior Tracker, Smart HUD, Threshold Logic, Menu Bar Status, Settings)
- [ ] All tests passing
- [ ] Developer ID Application certificate obtained from Apple Developer portal
- [ ] Code signing working with `codesign`
- [ ] Notarization working with `xcrun notarytool`
- [ ] Sparkle framework integrated for auto-updates
- [ ] License key system integrated (Paddle / LemonSqueezy / Gumroad)
- [ ] DMG creation pipeline working with `create-dmg`
- [ ] Privacy policy published on website
- [ ] Landing page live with download CTA

**Week -2: Beta Testing**
- [ ] Beta DMG distributed to 20-50 testers (developer community, Twitter/X followers)
- [ ] Feedback collected and P0/P1 issues addressed
- [ ] No P0 bugs reported in last 3 days
- [ ] Crash-free rate > 99.5%
- [ ] Gatekeeper testing passed on a clean Mac (first-launch experience verified)
- [ ] Accessibility permission onboarding flow tested end-to-end

**Week -1: Final Prep**
- [ ] Final build archived, signed, and notarized
- [ ] DMG stapled with `xcrun stapler staple`
- [ ] Landing page updated with final screenshots and download link
- [ ] Pricing page live with Paddle/LemonSqueezy checkout integration
- [ ] Support email configured (support@keyboardy.app or equivalent)
- [ ] Product Hunt submission drafted
- [ ] Hacker News "Show HN" post drafted
- [ ] Reddit r/macapps post drafted
- [ ] Press kit prepared (icon, screenshots, one-pager)

**Day of Launch**:
- [ ] Final notarized DMG uploaded to hosting (S3, Cloudflare R2, or website CDN)
- [ ] Sparkle appcast.xml published with first version entry
- [ ] Download link verified (downloads correctly, mounts DMG, app launches)
- [ ] Gatekeeper: app opens without "unidentified developer" warning
- [ ] Launch posts published (Hacker News, Reddit, Product Hunt, Twitter/X)
- [ ] Monitor crash reports and support emails

**Post-Launch (First Week)**:
- [ ] Monitor crash reports via integrated crash reporter
- [ ] Respond to all user feedback within 24 hours
- [ ] Address any P0 bugs with v1.0.1 hotfix
- [ ] Track downloads, license activations, and conversion rate
- [ ] Engage with launch post comments (HN, Reddit, PH)

---

## 1. Distribution Strategy

### 1.1 Why Direct Download (Not Mac App Store) for v1.0

Keyboardy requires **full Accessibility API access** for its core functionality:

1. **`AXUIElement` API** -- reads menu bar shortcuts from any application
2. **`CGEvent` tap** -- intercepts mouse clicks globally to track behavior
3. **`AXIsProcessTrusted()`** -- required for both of the above

**Mac App Store apps are sandboxed by default.** While Apple grants Accessibility entitlements (`com.apple.security.automation.apple-events`) to some apps, the full `CGEvent` tap functionality and unrestricted `AXUIElement` access that Keyboardy needs are not reliably available in the App Store sandbox. Apps like KeyCue, Homerow, and many other Accessibility-dependent tools distribute via direct download for this reason.

**v1.1+ Plan**: Evaluate Mac App Store submission with:
- Reduced functionality (reference-only mode without behavior tracking) OR
- Apply for specific Accessibility entitlements from Apple (review on case-by-case basis)
- Setapp distribution (no sandbox restrictions)

### 1.2 Code Signing & Notarization

Keyboardy must be signed with a **Developer ID Application certificate** (not Mac App Store distribution certificate) and notarized via Apple's notary service. This ensures Gatekeeper allows the app to launch without security warnings.

**Certificate Requirements**:
- Apple Developer Program membership ($99/year)
- Developer ID Application certificate (created in Apple Developer portal > Certificates)
- Developer ID Installer certificate (if distributing via .pkg instead of .dmg)

**Signing the App**:

```bash
# Sign the app bundle with Developer ID
codesign --force --deep --options runtime \
  --sign "Developer ID Application: [Your Name] ([Team ID])" \
  --timestamp \
  /path/to/build/Keyboardy.app

# Verify signing
codesign --verify --deep --strict /path/to/build/Keyboardy.app
spctl --assess --type exec /path/to/build/Keyboardy.app
```

**Important flags**:
- `--options runtime`: Enables Hardened Runtime (required for notarization)
- `--timestamp`: Embeds secure timestamp (required for notarization)
- `--deep`: Signs nested frameworks (including Sparkle)

**Notarization**:

```bash
# Create a ZIP for notarization (or submit the DMG directly)
ditto -c -k --keepParent /path/to/build/Keyboardy.app /path/to/Keyboardy.zip

# Submit for notarization
xcrun notarytool submit /path/to/Keyboardy.zip \
  --apple-id "your@apple.id" \
  --team-id "TEAMID123" \
  --password "app-specific-password" \
  --wait

# Check notarization status
xcrun notarytool info <submission-id> \
  --apple-id "your@apple.id" \
  --team-id "TEAMID123" \
  --password "app-specific-password"

# If issues, check the log
xcrun notarytool log <submission-id> \
  --apple-id "your@apple.id" \
  --team-id "TEAMID123" \
  --password "app-specific-password"
```

**Store credentials in Keychain** (recommended to avoid passing passwords in CLI):

```bash
xcrun notarytool store-credentials "notary-profile" \
  --apple-id "your@apple.id" \
  --team-id "TEAMID123" \
  --password "app-specific-password"

# Then use profile name instead of credentials
xcrun notarytool submit /path/to/Keyboardy.zip \
  --keychain-profile "notary-profile" \
  --wait
```

**Hardened Runtime Entitlements**:

Keyboardy requires specific entitlements for Accessibility API access. Create an `Entitlements.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <!-- Required for AXUIElement and CGEvent tap -->
    <key>com.apple.security.automation.apple-events</key>
    <true/>
</dict>
</plist>
```

**Note**: The Accessibility API does not require a specific entitlement in the Hardened Runtime -- it requires the user to grant permission in System Settings > Privacy & Security > Accessibility. The Hardened Runtime must be enabled (via `--options runtime`) but no special entitlement is needed for `AXUIElement` or `CGEvent` in a non-sandboxed app.

### 1.3 DMG Creation

Use `create-dmg` for a professional disk image with custom background, icon positioning, and app-to-Applications shortcut.

**Install create-dmg**:

```bash
brew install create-dmg
```

**Create DMG**:

```bash
create-dmg \
  --volname "Keyboardy" \
  --volicon "/path/to/Keyboardy.app/Contents/Resources/AppIcon.icns" \
  --background "/path/to/assets/dmg-background.png" \
  --window-pos 200 120 \
  --window-size 660 400 \
  --icon-size 100 \
  --icon "Keyboardy.app" 180 190 \
  --hide-extension "Keyboardy.app" \
  --app-drop-link 480 190 \
  --no-internet-enable \
  "Keyboardy-1.0.0.dmg" \
  "/path/to/build/Keyboardy.app"
```

**DMG Background Image**:
- Size: 660x400 pixels (matches window size)
- Content: Keyboardy branding on left, arrow pointing to Applications folder on right
- Format: PNG, retina-ready (1320x800 at 2x)
- Style: Dark gradient matching app brand, subtle keyboard motif

**Sign and notarize the DMG**:

```bash
# Sign the DMG
codesign --force --sign "Developer ID Application: [Your Name] ([Team ID])" \
  Keyboardy-1.0.0.dmg

# Submit DMG for notarization
xcrun notarytool submit Keyboardy-1.0.0.dmg \
  --keychain-profile "notary-profile" \
  --wait

# Staple the notarization ticket to the DMG
xcrun stapler staple Keyboardy-1.0.0.dmg

# Verify
spctl --assess --type open --context context:primary-signature Keyboardy-1.0.0.dmg
```

**DMG Naming Convention**: `Keyboardy-{version}.dmg` (e.g., `Keyboardy-1.0.0.dmg`)

### 1.4 Auto-Updates with Sparkle

Sparkle is the industry-standard update framework for direct-download Mac apps. Used by apps like VS Code (Electron variant), Sketch, Transmit, and many indie Mac apps.

**Integration**:

1. Add Sparkle via Swift Package Manager:
   ```
   https://github.com/sparkle-project/Sparkle
   ```

2. Add `SUFeedURL` to `Info.plist`:
   ```xml
   <key>SUFeedURL</key>
   <string>https://keyboardy.app/appcast.xml</string>
   ```

3. Add `SUPublicEDKey` to `Info.plist` (EdDSA public key for signature verification):
   ```xml
   <key>SUPublicEDKey</key>
   <string>YOUR_EDDSA_PUBLIC_KEY_HERE</string>
   ```

4. Generate EdDSA key pair:
   ```bash
   # Using Sparkle's generate_keys tool (included in Sparkle package)
   ./bin/generate_keys
   # Store the private key securely -- needed for signing updates
   # The public key goes in Info.plist as SUPublicEDKey
   ```

**Appcast XML** (`https://keyboardy.app/appcast.xml`):

```xml
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0"
  xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"
  xmlns:dc="http://purl.org/dc/elements/1.1/">
  <channel>
    <title>Keyboardy Updates</title>
    <link>https://keyboardy.app/appcast.xml</link>
    <description>Keyboardy release notes and updates</description>
    <language>en</language>
    <item>
      <title>Version 1.0.0</title>
      <sparkle:releaseNotesLink>
        https://keyboardy.app/release-notes/1.0.0.html
      </sparkle:releaseNotesLink>
      <pubDate>Mon, 01 Mar 2026 12:00:00 +0000</pubDate>
      <enclosure
        url="https://keyboardy.app/downloads/Keyboardy-1.0.0.dmg"
        sparkle:version="1"
        sparkle:shortVersionString="1.0.0"
        sparkle:edSignature="EDDSA_SIGNATURE_HERE"
        length="12345678"
        type="application/octet-stream" />
      <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
    </item>
  </channel>
</rss>
```

**Sign updates**:

```bash
# Sign the DMG/ZIP with Sparkle's sign_update tool
./bin/sign_update /path/to/Keyboardy-1.0.1.dmg
# Outputs the EdDSA signature to paste into appcast.xml
```

**Update check settings**:
- Default: Check for updates automatically on launch (configurable in Settings)
- Allow user to opt out of automatic checks
- Show release notes before applying update
- Support both DMG and ZIP update formats

### 1.5 License Key Management

For freemium with Pro upgrade, use a license key provider. Recommended options:

**Option A: Paddle (Recommended)**
- Full-service merchant of record (handles VAT/GST globally)
- Swift SDK for macOS license verification
- Checkout overlay or redirect
- License activation/deactivation API
- Revenue share: ~5% + payment processing
- Supports subscriptions and one-time purchases

**Option B: LemonSqueezy**
- Merchant of record (handles tax compliance)
- Simple API for license key verification
- Hosted checkout pages
- Supports subscriptions, one-time, and pay-what-you-want
- Revenue share: 5% + payment processing

**Option C: Gumroad**
- Simpler but less feature-rich
- Good for initial launch, can migrate later
- License key generation
- Revenue share: 10%

**License Verification Flow**:

```
1. User downloads Keyboardy (free tier -- 3 apps tracked)
2. User clicks "Upgrade to Pro" in menu bar dropdown or Settings
3. App opens checkout page (Paddle overlay or browser redirect)
4. User completes purchase, receives license key via email
5. User enters license key in Keyboardy Settings
6. App validates key via provider API (online check)
7. Key is cached locally for offline use
8. Pro features unlock: unlimited apps, detailed analytics
```

**Offline Grace Period**: If license validation fails (no internet), allow Pro features for 7 days before reverting to free tier. Re-validate on next internet connection.

**Free Tier Limits**:
- HUD notifications for up to 3 tracked apps
- Basic menu bar stats (today's efficiency %)
- No per-app detailed analytics
- No data export

**Pro Tier Unlocks**:
- Unlimited tracked apps
- Detailed per-app analytics and scorecard (v1.1)
- Data export (v1.2)
- Priority support
- Leaderboard participation (v1.1)

---

## 2. Website & Landing Page

### 2.1 Domain & Hosting

**Domain**: `keyboardy.app` (or `keyboardy.com`, `getkeyboardy.com` -- whichever is available)

**Hosting**: Static site on Vercel, Netlify, or Cloudflare Pages (free tier sufficient for launch)

**SSL**: Required (free via hosting provider or Let's Encrypt)

### 2.2 Landing Page Structure

**Above the Fold (Hero Section)**:

```
Headline:    "Your keyboard coach -- learns your habits, teaches what matters"
Subheadline: "Keyboardy watches how you work and only teaches you the keyboard
              shortcuts you actually need. No generic lists. No stale databases.
              Just personalized nudges that make you measurably faster."
CTA Button:  "Download Free" (primary) | "See Pricing" (secondary)
Visual:      Hero screenshot or animated GIF showing:
             1. User clicking a menu item
             2. Glassmorphic HUD appearing with shortcut suggestion
             3. Menu bar showing efficiency percentage
```

**Section 2: How It Works**:

```
Step 1: "Install & Grant Access"
  - Icon: Lock/Shield
  - "Keyboardy uses the macOS Accessibility API to read shortcuts from your
    apps. All data stays on your Mac -- nothing leaves your computer."

Step 2: "Use Your Apps Normally"
  - Icon: Mouse cursor + keyboard
  - "Keyboardy silently observes when you reach for the mouse for actions
    that have keyboard shortcuts. No disruption to your workflow."

Step 3: "Get Smart Reminders"
  - Icon: HUD notification
  - "When you repeatedly mouse-click an action that has a shortcut,
    Keyboardy shows you an elegant reminder -- only when the data says
    you need it."

Step 4: "Track Your Improvement"
  - Icon: Chart going up
  - "Your menu bar shows today's keyboard efficiency. Watch it climb as
    you build new muscle memory."
```

**Section 3: Feature Showcase**:

```
Feature Cards:
1. "Dynamic Shortcut Discovery"
   - Reads shortcuts directly from any app's menu bar -- always current
   - Screenshot: Menu bar scan results

2. "Behavioral Learning"
   - Tracks YOUR habits, not someone else's idea of important shortcuts
   - Screenshot: Per-app action ledger

3. "Smart HUD Notifications"
   - Glassmorphic overlay that only appears when data supports it
   - Screenshot: HUD showing shortcut suggestion with mouse rate

4. "Privacy-First"
   - All data stays on your Mac. No cloud. No tracking. No analytics.
   - Icon: Shield with check
```

**Section 4: Comparison (vs. Alternatives)**:

```
| Feature                  | Keyboardy | KeyCue | Mouseless | ShortcutFoo |
|--------------------------|-----------|--------|-----------|-------------|
| Dynamic discovery        |    Yes    |  Yes   |    No     |     No      |
| Learns YOUR habits       |    Yes    |   No   |    No     |     No      |
| Smart reminders          |    Yes    |   No   |    No     |     No      |
| Efficiency tracking      |    Yes    |   No   |    No     |     No      |
| Works in your workflow   |    Yes    |  Yes   |    No     |     No      |
| Native macOS             |    Yes    |  Yes   | Electron  |  Web-only   |
| Actively maintained      |    Yes    |  Yes   |   Dead    |     Yes     |
| Price                    | Free/$30yr| $40    |   $20     |   $96/yr    |
```

**Section 5: Pricing**:

(See Section 2.3 below for detailed pricing page)

**Section 6: FAQ**:

```
Q: Does Keyboardy track what I type?
A: No. Keyboardy only observes menu-bar mouse clicks and keyboard shortcuts.
   It does not log keystrokes, passwords, or any text input. All data is
   stored locally on your Mac and never transmitted anywhere.

Q: Why does Keyboardy need Accessibility access?
A: The macOS Accessibility API is the only way to read keyboard shortcuts
   from app menu bars and detect when you click menu items. This is the
   same API used by trusted tools like KeyCue, 1Password, and Bartender.

Q: Which apps does Keyboardy support?
A: Any macOS app with a standard menu bar. This includes Xcode, VS Code,
   Chrome, Safari, Figma, Sketch, Slack, Notion, Terminal, and hundreds
   more. Keyboardy discovers shortcuts automatically -- no configuration
   needed.

Q: Does Keyboardy work offline?
A: Yes. All core features work entirely offline. No internet connection
   is required.

Q: What macOS versions are supported?
A: macOS 14.0 Sonoma and later. Universal binary (Apple Silicon + Intel).

Q: Is there a free version?
A: Yes. The free tier tracks up to 3 apps with full HUD notifications
   and basic menu bar stats. Pro unlocks unlimited apps and detailed
   analytics.

Q: Can I get a refund?
A: Yes. 30-day money-back guarantee, no questions asked.
```

**Footer**:

```
Links: Privacy Policy | Terms of Service | Support | Press Kit
Contact: support@keyboardy.app
Social: Twitter/X | GitHub (for issue tracking)
```

### 2.3 Pricing Page

```
                    Free              Pro Monthly        Pro Annual         Lifetime
                    ----              -----------        ----------         --------
Price:              $0                $4.99/mo           $29.99/yr          $49.99
                                                        (save 50%)         (one-time)

Tracked Apps:       Up to 3           Unlimited          Unlimited          Unlimited
HUD Notifications:  Yes               Yes                Yes                Yes
Menu Bar Stats:     Basic             Detailed           Detailed           Detailed
Per-App Analytics:  No                Yes                Yes                Yes
Data Export:        No                Yes (v1.2)         Yes (v1.2)         Yes (v1.2)
Leaderboard:        No                Yes (v1.1)         Yes (v1.1)         Yes (v1.1)
Priority Support:   No                Yes                Yes                Yes

CTA:                [Download Free]   [Start Pro]        [Start Pro]        [Buy Lifetime]
                                      7-day free trial   7-day free trial   30-day guarantee
```

**Pricing Psychology Notes**:
- Anchor with monthly ($4.99/mo = $59.88/yr) to make annual ($29.99/yr) look like a deal
- Lifetime ($49.99) captures the Mac indie market preference for one-time purchases
- Free tier is genuinely useful (3 apps covers most users' primary workflow)
- 7-day free trial for Pro monthly/annual removes friction
- 30-day money-back guarantee on lifetime purchase

### 2.4 Download Page

**Direct Download CTA**:

```
[Download Keyboardy 1.0.0]
Free -- macOS 14.0+  |  Universal (Apple Silicon + Intel)  |  ~10 MB

SHA-256: abc123...
```

- Provide SHA-256 hash for security-conscious users
- Show macOS version requirement clearly
- Link to release notes for current version
- Show Sparkle will handle future updates automatically

---

## 3. Privacy Policy

### 3.1 Privacy Policy (Full Text)

Host at: `https://keyboardy.app/privacy`

```
KEYBOARDY PRIVACY POLICY
Last Updated: [Launch Date]

1. OVERVIEW

Keyboardy is a macOS application that helps you learn keyboard shortcuts by
observing your mouse and keyboard usage patterns. This privacy policy explains
what data Keyboardy collects, how it is stored, and your rights regarding
that data.

THE SHORT VERSION: All your data stays on your Mac. We do not collect,
transmit, or store any of your usage data on our servers. Period.

2. DATA COLLECTION

Keyboardy collects the following data, ALL of which is stored LOCALLY on
your Mac and NEVER transmitted to any server:

a) Menu Bar Shortcuts
   - Application names and bundle identifiers
   - Menu item names and their associated keyboard shortcuts
   - Purpose: To know which actions have keyboard shortcuts

b) Usage Events
   - When you click a menu item via mouse (action name, timestamp, app)
   - When you use a keyboard shortcut (action name, timestamp, app)
   - Mouse-to-keyboard ratio per action
   - Purpose: To learn your habits and show relevant shortcut suggestions

c) Aggregate Statistics
   - Daily keyboard efficiency percentage
   - Per-app efficiency scores
   - Improvement trends over time
   - Purpose: To show you your progress in the menu bar and settings

Keyboardy does NOT collect:
   - Keystrokes or text input
   - Passwords or sensitive data
   - Screen content or screenshots
   - File names or document content
   - Browser history or URLs
   - Personal information (name, email, etc.) unless you provide it for
     license activation

3. DATA STORAGE

All behavioral data is stored in a local SwiftData database on your Mac at:
~/Library/Application Support/Keyboardy/

This data is:
   - Encrypted at rest by macOS FileVault (if enabled)
   - Accessible only to the Keyboardy app
   - Never synced to iCloud or any cloud service
   - Never transmitted over the network

4. DATA RETENTION

   - Action events: Rolling 90-day window (older events are deleted)
   - Aggregate statistics: Kept indefinitely (until you delete them)
   - You can delete all data at any time from Settings > Reset Data

5. NETWORK USAGE

Keyboardy makes network requests ONLY for:
   a) License key validation (Pro tier) -- communicates with [Paddle/
      LemonSqueezy] to verify your license. Only your license key is sent.
   b) Update checks (Sparkle) -- checks keyboardy.app/appcast.xml for new
      versions. Only your current app version is sent.

No behavioral data, usage patterns, or personal information is ever
transmitted.

6. THIRD-PARTY SERVICES

   a) [Paddle/LemonSqueezy] -- Payment processing and license management.
      Their privacy policy applies to purchase transactions.
   b) Sparkle -- Open-source update framework. Checks for updates from
      our server. No user data is transmitted.

7. ACCESSIBILITY API

Keyboardy uses the macOS Accessibility API to:
   - Read menu bar item names and keyboard shortcuts
   - Detect when you click on menu items

This is the same API used by trusted macOS tools like 1Password, Bartender,
KeyCue, and many others. Keyboardy does NOT use the Accessibility API to
read screen content, form fields, or any text you type.

8. CRASH REPORTING

In v1.0, Keyboardy does not include any third-party crash reporting SDK.
If the app crashes, macOS may collect a crash report through its built-in
reporting system (Apple's standard crash reporter). No crash data is sent
to us unless you explicitly choose to share it.

Future versions may include opt-in crash reporting (you will be asked for
consent before any data is sent).

9. CHILDREN'S PRIVACY

Keyboardy does not knowingly collect data from children under 13. The app
does not require an account and does not collect personal information.

10. YOUR RIGHTS

You have the right to:
   - View all data Keyboardy has collected (visible in Settings > Apps)
   - Delete all data at any time (Settings > Reset Data)
   - Delete data for specific apps (Settings > Apps > [App] > Reset)
   - Uninstall Keyboardy and all data is removed with the app

11. CHANGES TO THIS POLICY

We will update this policy if our data practices change. Changes will be
posted at keyboardy.app/privacy with an updated date.

12. CONTACT

Questions about privacy? Email: privacy@keyboardy.app
```

### 3.2 Privacy Manifest (PrivacyInfo.xcprivacy)

**Location**: `Keyboardy/Resources/PrivacyInfo.xcprivacy`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <!-- No third-party tracking -->
    <key>NSPrivacyTracking</key>
    <false/>

    <key>NSPrivacyTrackingDomains</key>
    <array/>

    <!-- Data collected (all local) -->
    <key>NSPrivacyCollectedDataTypes</key>
    <array>
        <!-- We collect usage data but it never leaves the device -->
        <!-- No collected data types that are transmitted to us -->
    </array>

    <!-- Required Reason API Usage -->
    <key>NSPrivacyAccessedAPITypes</key>
    <array>
        <!-- UserDefaults for app preferences -->
        <dict>
            <key>NSPrivacyAccessedAPIType</key>
            <string>NSPrivacyAccessedAPICategoryUserDefaults</string>
            <key>NSPrivacyAccessedAPITypeReasons</key>
            <array>
                <string>CA92.1</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
```

**Note**: Since all behavioral data is stored locally and never transmitted, no `NSPrivacyCollectedDataTypes` entries are required for the data that stays on-device. The privacy manifest is primarily needed for the App Store (v1.1+), but including it from v1.0 is good practice.

---

## 4. Pre-Release Checklist

### 4.1 Development Complete

- [ ] **Shortcut Sniffer**: AXUIElement-based menu bar scanning working for all standard macOS apps
- [ ] **Behavior Tracker**: CGEvent tap correctly logging mouse clicks on menu items and keyboard shortcut usage
- [ ] **Smart HUD**: Glassmorphic NSPanel appearing with correct shortcut, action name, and mouse rate
- [ ] **Threshold Logic**: Three-condition gate (mouse rate > threshold, action count > minimum, cooldown elapsed) working correctly
- [ ] **Menu Bar Status**: NSStatusItem showing keyboard efficiency percentage, dropdown with top 3 suggestions
- [ ] **Settings**: General, Thresholds, and Apps tabs functional; all settings persist across restarts
- [ ] **Onboarding**: Welcome screen, Accessibility permission guide, permission verification flow complete
- [ ] **Free/Pro Gating**: 3-app limit enforced for free tier; license key entry and validation working
- [ ] **Launch at Login**: `SMAppService` or `LSSharedFileList` integration for login item
- [ ] No TODO comments or debug code in release build
- [ ] No hardcoded API keys or test credentials
- [ ] All SwiftUI previews working (for developer convenience)
- [ ] Universal binary builds for both Apple Silicon and Intel

### 4.2 Testing Complete

- [ ] Unit tests pass for: Threshold Logic, mouse rate calculation, action ledger, data persistence
- [ ] Integration tests pass for: Shortcut Sniffer + Behavior Tracker + HUD trigger flow
- [ ] Manual testing on macOS 14 Sonoma, macOS 15 Sequoia
- [ ] Manual testing on Apple Silicon Mac (M1/M2/M3/M4)
- [ ] Manual testing on Intel Mac (if still supporting)
- [ ] Tested with popular apps: Xcode, VS Code, Chrome, Safari, Figma, Slack, Terminal, Finder
- [ ] Tested with apps that have dynamic menus (Xcode changes menus per file type)
- [ ] Dark mode tested (HUD, menu bar, settings all adapt)
- [ ] Reduced Motion setting respected (HUD uses fade instead of slide)
- [ ] VoiceOver tested on Settings window
- [ ] Full keyboard navigation in Settings window
- [ ] Edge cases tested:
  - [ ] App with no menu bar (menu bar-only utility)
  - [ ] App with very long menu bar (many top-level menus)
  - [ ] Rapid menu clicks (debounce working)
  - [ ] Fullscreen app (HUD suppressed)
  - [ ] No data state (first launch)
  - [ ] 100% keyboard efficiency state
  - [ ] Multiple displays
  - [ ] Accessibility permission revoked while app is running
- [ ] Performance verified:
  - [ ] Background CPU < 2% average
  - [ ] Memory < 50MB resident
  - [ ] HUD appears within 200ms of trigger
  - [ ] Menu bar scan < 500ms per app
- [ ] No memory leaks (checked with Instruments > Leaks)
- [ ] Battery impact negligible (checked with Activity Monitor energy tab)

### 4.3 Build & Signing Complete

- [ ] Release build configuration active (optimization, symbol stripping, dead code stripping)
- [ ] App signed with Developer ID Application certificate
- [ ] Hardened Runtime enabled
- [ ] Entitlements file includes only necessary entitlements
- [ ] Notarization submitted and approved
- [ ] DMG created with `create-dmg`
- [ ] DMG signed and notarized
- [ ] Stapling applied (`xcrun stapler staple`)
- [ ] Gatekeeper test on a clean Mac: app opens without warning
- [ ] First-launch experience: user sees standard macOS "downloaded from internet" dialog, clicks Open, app launches normally

### 4.4 Infrastructure Ready

- [ ] Website live with landing page, pricing, privacy policy, FAQ
- [ ] Download link serving correct DMG
- [ ] Sparkle appcast.xml published and accessible
- [ ] License key system operational (Paddle/LemonSqueezy dashboard configured)
- [ ] Support email configured and receiving test emails
- [ ] DNS/SSL properly configured
- [ ] Pricing tiers configured in payment provider:
  - [ ] Pro Monthly: $4.99/month recurring
  - [ ] Pro Annual: $29.99/year recurring
  - [ ] Lifetime: $49.99 one-time

---

## 5. Build Configuration

### 5.1 Version Numbering

**Semantic Versioning**: MAJOR.MINOR.PATCH

```
Version: 1.0.0
  MAJOR (1): Initial release / breaking changes
  MINOR (0): New features, backwards compatible
  PATCH (0): Bug fixes only

Planned versions:
- 1.0.0: Initial launch (direct download)
- 1.0.1: Bug fix release (1-2 weeks post-launch)
- 1.1.0: Analytics scorecard, web leaderboard, spaced repetition,
         Mac App Store + Setapp distribution
- 1.2.0: Focused learning sessions, toolbar button mapping,
         export/share reports, localization
- 2.0.0: Major update (TBD based on user feedback)
```

**Build Number**: Auto-increment integer (1, 2, 3, ...)

### 5.2 Build Configuration

**Debug**:
```
Optimization Level: None [-O0]
Swift Compilation Mode: Incremental
Active Compilation Conditions: DEBUG
Code Signing Identity: Apple Development
```

**Release**:
```
Optimization Level: Optimize for Speed [-O]
Swift Compilation Mode: Whole Module Optimization
Strip Swift Symbols: Yes
Strip Debug Symbols During Copy: Yes
Dead Code Stripping: Yes
Code Signing Identity: Developer ID Application
Other Code Signing Flags: --options runtime --timestamp
Provisioning Profile: None (not needed for Developer ID)
```

### 5.3 Xcode Project Settings

```
Product Name: Keyboardy
Bundle Identifier: com.keyboardy.app (or appropriate domain)
Deployment Target: macOS 14.0
Architectures: Universal (arm64, x86_64)
Info.plist:
  - LSUIElement: true (menu bar agent -- no dock icon)
  - SUFeedURL: https://keyboardy.app/appcast.xml
  - SUPublicEDKey: [EdDSA public key]
  - NSAppleEventsUsageDescription: "Keyboardy needs access to read
    keyboard shortcuts from your apps."
```

**LSUIElement = true**: This makes Keyboardy a menu bar agent app. It will not appear in the Dock and has no main window -- only the menu bar icon and settings window.

### 5.4 Dependencies

| Dependency | Purpose | Integration |
|-----------|---------|-------------|
| Sparkle 2.x | Auto-updates | Swift Package Manager |
| SwiftData | Local data persistence | Built into macOS 14+ |
| [Paddle/LemonSqueezy SDK] | License validation | Swift Package Manager or manual |

**Minimize dependencies.** Keyboardy's core functionality uses only macOS system frameworks:
- AppKit (NSPanel, NSVisualEffectView, NSStatusItem)
- Accessibility (AXUIElement)
- CoreGraphics (CGEvent)
- SwiftUI (Settings window)
- SwiftData (persistence)

---

## 6. Beta Testing

### 6.1 Beta Distribution (Direct DMG)

Since v1.0 is direct-download, beta testing uses the same DMG distribution channel:

**Beta Build**:
- Use a separate bundle identifier: `com.keyboardy.app.beta` (or same bundle ID with beta flag)
- Version: `1.0.0-beta.1`, `1.0.0-beta.2`, etc.
- Code-signed and notarized (same process as release)
- Distribute via private download link (not public website)

**Beta Testers**:
- Recruit 20-50 testers from:
  - Personal developer network
  - Twitter/X followers (Mac developer community)
  - Reddit r/macapps, r/macdev (ask for beta testers)
  - Hacker News (post in monthly "Who wants to be a beta tester?" thread)
  - Friends and colleagues

**Beta Feedback**:
- Set up a feedback channel:
  - GitHub Issues (if repo is public) or GitHub Discussions
  - Discord server (quick community feedback)
  - Simple feedback form (Google Forms or Tally.so)
  - Email: beta@keyboardy.app

**Beta Testing Checklist**:
- [ ] Beta DMG works on clean Mac (no development tools installed)
- [ ] Onboarding flow is clear and Accessibility permission is granted successfully
- [ ] HUD appears correctly after sufficient usage data collected
- [ ] No false-positive HUDs (notifications for actions user doesn't repeat)
- [ ] No crashes reported in 3+ days of continuous use
- [ ] Performance is acceptable (no noticeable CPU/battery impact)
- [ ] Settings persist across app restarts
- [ ] Launch at login works correctly
- [ ] Beta testers can articulate the value proposition after 1 week of use

### 6.2 Future: TestFlight Beta (v1.1 App Store Version)

When preparing the Mac App Store version for v1.1, use TestFlight:

1. Upload build to App Store Connect
2. Create internal testing group (up to 100 testers, no review needed)
3. Create external testing group (up to 10,000 testers, requires beta review)
4. Distribute TestFlight link
5. Collect feedback via TestFlight's built-in feedback mechanism

---

## 7. Marketing Strategy

### 7.1 Launch Timeline

**Week -4: Pre-Launch Preparation**
- [ ] Landing page live (even if sparse)
- [ ] "Coming soon" email capture form
- [ ] Twitter/X account active, posting about keyboard shortcut tips
- [ ] Build in public: share development progress on Twitter/X
- [ ] Connect with Mac developer community (quote-tweet interesting shortcut discussions)

**Week -2: Beta Launch**
- [ ] Announce beta on Twitter/X: "Building a keyboard coach for macOS -- looking for beta testers"
- [ ] Post in r/macapps: "Looking for beta testers for Keyboardy -- a keyboard shortcut trainer"
- [ ] Reach out to 5-10 Mac utility bloggers/YouTubers with early access
- [ ] Collect testimonials from beta testers for launch day

**Week -1: Pre-Launch Hype**
- [ ] Finalize all marketing assets (screenshots, hero image, demo GIF/video)
- [ ] Draft all launch posts (HN, Reddit, PH, Twitter/X)
- [ ] Schedule launch for a Tuesday or Wednesday (best for HN/PH engagement)
- [ ] Prepare press kit: icon (multiple sizes), screenshots, one-pager PDF, founder bio

**Day 0: Launch Day**
- [ ] Publish full landing page with download link
- [ ] Submit to Product Hunt (between 12:01 AM - 7:00 AM PST for full-day visibility)
- [ ] Post to Hacker News: "Show HN: Keyboardy -- A keyboard coach that learns your macOS habits"
- [ ] Post to Reddit r/macapps (follow subreddit rules carefully)
- [ ] Post to Reddit r/macdev
- [ ] Post to Twitter/X with demo GIF
- [ ] Post to LinkedIn (professional audience)
- [ ] Email launch announcement to beta testers and email list

### 7.2 Launch Posts

**Hacker News (Show HN)**:

```
Title: Show HN: Keyboardy -- A keyboard coach that learns your macOS habits

Body:
Hi HN! I built Keyboardy because I kept forgetting keyboard shortcuts
despite "knowing" they existed. I'd click Edit > Find and Replace
instead of Cmd+Shift+H out of pure muscle memory.

Existing tools either show you a static list of ALL shortcuts (KeyCue)
or make you drill flashcards disconnected from your workflow
(ShortcutFoo). Neither approach sticks.

Keyboardy takes a different approach:

1. It reads shortcuts directly from your apps' menu bars (always
   current, no stale database)
2. It silently tracks when you use the mouse for actions that have
   keyboard shortcuts
3. After you repeatedly mouse-click the same action (e.g., 8 out of
   10 times), it shows an elegant HUD: "Try Cmd+Shift+H instead"
4. As you start using the shortcut, the reminders stop

It's a menu bar agent -- no dock icon, < 2% CPU, all data stays local.

Free tier tracks 3 apps. Pro ($30/yr or $50 lifetime) unlocks unlimited.

Tech: Swift/SwiftUI, macOS Accessibility API (AXUIElement for menu
scanning, CGEvent tap for click detection), SwiftData, Sparkle for
updates.

Would love feedback! What shortcuts do you always forget?

https://keyboardy.app
```

**Reddit r/macapps**:

```
Title: I built Keyboardy -- a keyboard shortcut coach that learns
your actual habits [Free / $30yr]

Body:
I've been working on Keyboardy for the past few months. It's a menu
bar app that watches when you click menu items that have keyboard
shortcuts, and after you do it enough times, it shows you a subtle
reminder of the shortcut you should be using.

Unlike KeyCue (which shows ALL shortcuts) or ShortcutFoo (flashcards
in a browser), Keyboardy only teaches you the shortcuts YOU
specifically keep forgetting.

How it works:
- Reads shortcuts from any app's menu bar using macOS Accessibility API
- Tracks mouse clicks on menu items vs keyboard shortcut usage
- Shows a glassmorphic HUD only when your mouse-rate exceeds a
  threshold (configurable)
- Menu bar icon shows your keyboard efficiency %

Privacy: Everything stays on your Mac. No cloud, no tracking, no
analytics.

Requirements: macOS 14+, Accessibility permission

Free: 3 apps tracked
Pro: $4.99/mo, $29.99/yr, or $49.99 lifetime

Download: https://keyboardy.app

Happy to answer any questions!
```

**Product Hunt**:

```
Tagline: "The keyboard coach that learns your macOS habits"

Description:
Keyboardy watches how you work and teaches you the keyboard shortcuts
you actually need.

- Reads shortcuts directly from your apps (always current)
- Tracks when you mouse-click actions that have shortcuts
- Shows elegant reminders only when data supports it
- Menu bar shows your keyboard efficiency score

All data stays on your Mac. Free for 3 apps. Pro for unlimited.

Topics: macOS, Productivity, Developer Tools, Keyboard Shortcuts
```

**Twitter/X Launch Thread**:

```
Tweet 1 (hook):
I keep forgetting keyboard shortcuts.

I "know" Cmd+Shift+H opens Find and Replace. But my hand reaches
for the mouse anyway.

So I built @keyboardyapp -- a keyboard coach that watches your
actual habits and only teaches shortcuts you need.

It's live today. [link]

Tweet 2 (how it works):
How Keyboardy works:

1. Reads shortcuts from your apps' menus (always up-to-date)
2. Silently watches when you mouse-click a shortcuttable action
3. After 8+ mouse clicks with 80%+ mouse rate, shows a reminder
4. As you learn the shortcut, reminders stop

It's like a spaced repetition system, but for your real workflow.

Tweet 3 (differentiation):
Why not just use KeyCue?

KeyCue shows you ALL shortcuts.
Keyboardy teaches you the ONES YOU NEED.

KeyCue is a reference. Keyboardy is a coach.

Tweet 4 (privacy + tech):
Privacy: ALL data stays on your Mac.
Tech: Native Swift, <2% CPU, <50MB memory
APIs: AXUIElement for menus, CGEvent for clicks
Updates: Sparkle framework

No Electron. No cloud. No tracking.

Tweet 5 (pricing + CTA):
Pricing:
- Free: 3 apps tracked
- Pro: $4.99/mo, $29.99/yr, or $49.99 lifetime

Download: keyboardy.app

I'd love your feedback. What shortcuts do you always forget?
```

### 7.3 Content Marketing (First 4 Weeks Post-Launch)

**Blog Posts** (publish on keyboardy.app/blog and cross-post to dev.to, Medium):

1. **"I Built a Keyboard Coach for macOS -- Here's What I Learned"** (Launch week)
   - Personal story: why you built it, technical decisions, launch experience
   - Target: HN/dev audience

2. **"The 20 Keyboard Shortcuts macOS Developers Forget Most"** (Week 2)
   - Data-driven (from beta testers' anonymized aggregate data, if available)
   - Target: SEO for "macOS keyboard shortcuts"

3. **"Why You Keep Reaching for the Mouse (And How to Stop)"** (Week 3)
   - Behavioral psychology of habit formation, muscle memory
   - Target: broader productivity audience

4. **"How I Use the macOS Accessibility API to Read Any App's Shortcuts"** (Week 4)
   - Technical deep-dive for developer audience
   - Target: HN, dev.to, macOS developer community

### 7.4 Influencer & Press Outreach

**Mac Utility Bloggers / YouTubers**:

| Contact | Platform | Audience | Approach |
|---------|----------|----------|----------|
| MacStories (Federico Viticci) | Blog + podcast | Mac power users | Email with press kit + promo code |
| 9to5Mac | Blog | Broad Mac audience | Press release + DMG download |
| Six Colors (Jason Snell) | Blog + podcast | Mac enthusiasts | Personal email, offer interview |
| Chris Lawley | YouTube | Mac productivity | Free license + demo video |
| Brandon Butch | YouTube | Apple ecosystem | Free license |
| MacSparky (David Sparks) | Blog + podcast | Mac power users | Email + press kit |

**Developer-Focused**:

| Contact | Platform | Audience | Approach |
|---------|----------|----------|----------|
| Swift by Sundell | Blog + podcast | Swift developers | Technical angle, share API approach |
| iOS Dev Weekly | Newsletter | iOS/macOS devs | Submit for inclusion |
| The.swift" community | Twitter/X | Swift devs | Engage with community, share dev story |

**Email Template for Press/Bloggers**:

```
Subject: Keyboardy -- A keyboard coach that learns your macOS habits
(new Mac app)

Hi [Name],

I'm [Your Name], and I just launched Keyboardy -- a macOS menu bar
app that teaches you keyboard shortcuts by watching your actual
habits.

Unlike KeyCue (reference-only) or ShortcutFoo (web flashcards),
Keyboardy silently tracks when you reach for the mouse for actions
that have shortcuts, and only shows you a reminder when the data
says you need it.

Key highlights:
- Reads shortcuts from any app's menu bar (always current)
- Shows reminders only after repeated mouse usage (not nagging)
- Menu bar shows keyboard efficiency score
- All data stays local -- no cloud, no tracking
- Free for 3 apps / Pro at $29.99/yr

I'd love to offer you a free Pro license to try it. I've also
attached a press kit with screenshots and icon assets.

Would you be interested in taking a look?

Best,
[Your Name]
keyboardy.app
```

### 7.5 Community Engagement (Ongoing)

**Where to be active**:
- **Twitter/X**: Post keyboard shortcut tips daily, engage with #MacApps #ProductivityTips #SwiftUI
- **Reddit**: r/macapps, r/macdev, r/productivity, r/vim (keyboard-first audience)
- **Hacker News**: Engage in keyboard/productivity discussions, don't spam
- **Indie Hackers**: Share revenue/growth updates monthly
- **Mac developer Slack/Discord**: Join communities, help others, mention Keyboardy when relevant

**Content Calendar** (weekly):
- Monday: Keyboard shortcut tip (specific app + shortcut)
- Wednesday: Development update or feature preview
- Friday: User spotlight or "keyboard efficiency of the week" stat

### 7.6 SEO Strategy

**Target Keywords** (for landing page and blog):
- "keyboard shortcut trainer mac" (low competition, high intent)
- "learn keyboard shortcuts macos" (medium competition)
- "keyboard shortcut helper mac" (medium competition)
- "keyboard coach mac" (low competition -- we create this category)
- "mouseless mac" (captures users searching for dead Mouseless app)
- "keycue alternative" (captures comparison shoppers)
- "cheatsheet mac replacement" (captures CheatSheet users)

**On-Page SEO**:
- Title tag: "Keyboardy -- Your Keyboard Coach for macOS | Learn Shortcuts by Doing"
- Meta description: "Keyboardy watches your macOS habits and teaches you keyboard shortcuts you actually need. Free for 3 apps. No stale databases -- reads shortcuts from your apps in real time."
- H1: Contains primary keyword
- Alt text on all images
- Schema markup (SoftwareApplication)

---

## 8. App Store Metadata (Prepared for v1.1)

Prepare this now so it's ready when the Mac App Store version ships.

### 8.1 Basic Information

**App Name**: Keyboardy - Keyboard Coach (29 characters)
- Under 30-character limit
- Contains primary keyword ("Keyboard")
- Descriptive suffix for discoverability

**Subtitle**: Learn shortcuts by doing (24 characters)
- Under 30-character limit
- Benefit-focused
- Contains keyword ("shortcuts")

**Primary Category**: Productivity

**Secondary Category**: Utilities

**Content Rating**: 4+ (no objectionable content)

**Pricing**: Free with In-App Purchases (Freemium)

### 8.2 Description

**Promotional Text** (170 characters, updateable without review):

```
Your keyboard coach for macOS. Watches your habits, teaches shortcuts you actually need. All data stays on your Mac. Free for 3 apps.
```
(134 characters)

**Full Description** (4000 characters max):

```
Keyboardy is the keyboard coach that learns YOUR habits.

Most Mac users know keyboard shortcuts are faster than clicking. But
knowing a shortcut and actually using it are two different things. Your
hand reaches for the mouse out of habit, and that shortcut you "learned"
last week is already forgotten.

Keyboardy fixes this by watching how you actually work -- not by showing
you a generic list of shortcuts.

HOW IT WORKS

1. AUTOMATIC DISCOVERY
Keyboardy reads keyboard shortcuts directly from any app's menu bar.
No stale databases. No manual configuration. Shortcuts are always
current because they come from the running app itself.

2. BEHAVIORAL LEARNING
Keyboardy silently observes when you click menu items that have keyboard
shortcuts. It builds a personal profile of YOUR habits -- which shortcuts
you use, which you forget, and which you keep reaching for the mouse.

3. SMART REMINDERS
After you repeatedly mouse-click an action (for example, Edit > Find
and Replace 8 out of 10 times), Keyboardy shows an elegant glassmorphic
notification: "Try Cmd+Shift+H instead." As you learn the shortcut,
the reminders stop.

4. TRACK YOUR PROGRESS
Your menu bar icon shows today's keyboard efficiency percentage. Watch
it climb as you build new muscle memory.

KEY FEATURES

- Dynamic shortcut discovery from any app's menu bar
- Behavioral learning from YOUR individual usage patterns
- Smart HUD notifications that feel earned, not nagging
- Configurable thresholds: when to show reminders, how often
- Per-app tracking and configuration
- Menu bar efficiency score with daily trend
- Works with Xcode, VS Code, Chrome, Safari, Figma, Slack, and more
- Native Swift app: lightweight, fast, low battery impact

PRIVACY-FIRST

All your data stays on your Mac. No cloud. No tracking. No analytics.
No account required. Keyboardy never transmits your usage data anywhere.

PRICING

Free: Track up to 3 apps with full HUD notifications
Pro: Unlimited apps, detailed analytics, and priority support
  - $4.99/month
  - $29.99/year (save 50%)
  - $49.99 lifetime (one-time purchase)

REQUIREMENTS

- macOS 14.0 Sonoma or later
- Accessibility permission (for reading menu shortcuts)

ABOUT

Built by a developer who kept forgetting keyboard shortcuts despite
"knowing" they existed. KeyCue shows you ALL shortcuts. Keyboardy
teaches you the ONES YOU NEED.

Questions? support@keyboardy.app
```
(approximately 2,000 characters)

**What's New** (Version 1.0.0):

```
Initial Release!

Introducing Keyboardy -- your keyboard coach for macOS.

- Automatic shortcut discovery from any app's menu bar
- Behavioral learning tracks your mouse vs. keyboard habits
- Smart HUD notifications when you keep reaching for the mouse
- Configurable thresholds and per-app settings
- Menu bar efficiency score

All data stays on your Mac. Free for 3 apps.

We'd love to hear your feedback! support@keyboardy.app
```

### 8.3 Keywords

**Keyword Field** (100 characters, comma-separated, no spaces):

```
shortcuts,trainer,keyboard,coach,productivity,efficiency,mouse,learn,hotkeys,keycue,cheatsheet,menu
```
(99 characters)

**Keyword Strategy**:
- "shortcuts" -- highest volume keyword in the category
- "trainer" -- differentiates from reference tools
- "keyboard" -- core category keyword
- "coach" -- unique positioning
- "productivity" -- broad category
- "efficiency" -- benefit-focused
- "mouse" -- captures users searching for mouse-reduction tools
- "learn" -- action-oriented
- "hotkeys" -- alternate term for shortcuts
- "keycue" -- competitor name captures comparison shoppers (allowed if not trademarked in keyword field)
- "cheatsheet" -- captures users of discontinued CheatSheet app
- "menu" -- contextual keyword

**Do NOT include** (already indexed from app name/subtitle):
- "keyboardy" (app name)
- "macos" / "mac" (platform -- automatically indexed)

### 8.4 Support Information

**Support URL**: https://keyboardy.app/support
**Marketing URL**: https://keyboardy.app
**Privacy Policy URL**: https://keyboardy.app/privacy
**Copyright**: 2026 [Your Name or Company Name]

---

## 9. App Store Assets (for Website + Future App Store)

### 9.1 App Icon

**Requirements**:
- Size: 1024x1024 pixels (source), plus all macOS icon sizes
- Format: PNG (no transparency for App Store; macOS icons support transparency)
- Color space: sRGB or Display P3

**Design Direction**:
- Symbol: Stylized keyboard key or keyboard silhouette with a subtle "learning" indicator (upward arrow, lightbulb, or spark)
- Colors: Cool blue or purple gradient (evokes productivity + technology)
- Style: Modern macOS icon style (rounded rectangle with depth/shadow)
- Should be recognizable at 16x16 in the menu bar

**macOS Icon Sizes** (for Assets.xcassets):
- 16x16, 32x32 (menu bar, Finder sidebar)
- 64x64, 128x128 (Finder list, Spotlight)
- 256x256, 512x512, 1024x1024 (Finder, About window, App Store)

### 9.2 Screenshots (for Website + Future App Store)

**macOS Screenshot Sizes**:
- Mac: 2880x1800 pixels (Retina 16" display) or 2560x1600 (Retina 14")

**Screenshot Strategy (5 screenshots)**:

**Screenshot 1: Hero -- The Value Proposition**
```
Content: Full desktop showing an app (e.g., VS Code) with the
         Keyboardy HUD appearing in the corner
Caption: "Your keyboard coach -- learns your habits"
Focus:   HUD showing "Find and Replace -- Try Cmd+Shift+H (80% mouse rate)"
```

**Screenshot 2: Menu Bar Status**
```
Content: Close-up of the Keyboardy menu bar dropdown
Caption: "Track your efficiency at a glance"
Focus:   "Today: 72% (up 5%)" with top 3 shortcut suggestions listed
```

**Screenshot 3: Smart HUD in Action**
```
Content: Side-by-side: User clicking menu item | HUD appearing with shortcut
Caption: "Gentle reminders only when you need them"
Focus:   Glassmorphic HUD with shortcut, action name, and mouse rate
```

**Screenshot 4: Settings -- Customize Everything**
```
Content: Settings window showing Thresholds tab
Caption: "Fine-tune when and how often you see reminders"
Focus:   Sliders for mouse rate threshold, action count, cooldown
```

**Screenshot 5: Per-App Tracking**
```
Content: Settings > Apps tab showing multiple apps with efficiency scores
Caption: "Per-app tracking for every tool you use"
Focus:   List of apps with enable/disable toggles and efficiency %
```

### 9.3 App Preview Video (Recommended)

**Duration**: 20-30 seconds
**Format**: MOV or MP4, H.264, 2880x1800 or matching display resolution

**Storyboard**:

```
0-3s:   Problem
        Visual: Screen recording -- user clicking Edit > Find and Replace
                in VS Code via mouse. Cursor path highlighted.
        Text overlay: "Sound familiar?"

4-8s:   Meet Keyboardy
        Visual: Keyboardy icon appears in menu bar. Brief flash of
                onboarding (Accessibility permission granted).
        Text: "Meet Keyboardy"

9-16s:  How it works
        Visual: User clicks menu items a few times. HUD appears with
                glassmorphic style showing shortcut suggestion.
        Text: "Smart reminders when you need them"

17-22s: Track improvement
        Visual: Menu bar dropdown showing efficiency going up over time.
                Quick cuts of HUD for different apps.
        Text: "Watch your efficiency climb"

23-27s: Privacy + CTA
        Visual: "All data stays on your Mac" with shield icon.
        Text: "Free for 3 apps. Download at keyboardy.app"

28-30s: Logo
        Visual: Keyboardy icon + "keyboardy.app"
```

**Production Tips**:
- Record actual screen at native resolution (QuickTime Player)
- Use ScreenFlow or OBS for annotations/overlays
- Add subtle background music (royalty-free, upbeat)
- Keep text large and on-screen for at least 2 seconds each
- Show real apps (VS Code, Xcode, Figma) for credibility

---

## 10. ASO Strategy

### 10.1 Keyword Research & Targeting

**Primary Keywords** (high priority, low-medium competition):

| Keyword | Estimated Volume | Competition | Priority |
|---------|-----------------|-------------|----------|
| keyboard shortcuts mac | Medium | Medium | 1 |
| shortcut trainer | Low | Low | 1 |
| keyboard coach | Very Low | Very Low | 1 (category creation) |
| learn keyboard shortcuts | Low-Medium | Low | 1 |
| keyboard efficiency | Low | Very Low | 2 |
| keycue alternative | Low | Very Low | 2 |
| cheatsheet mac | Low-Medium | Low | 2 |
| mouse free mac | Low | Very Low | 2 |
| mac productivity tool | Medium | High | 3 |
| shortcut helper | Low | Low | 2 |

**Keyword Placement Strategy**:
- **App Name**: "Keyboardy - Keyboard Coach" (contains "Keyboard" and "Coach")
- **Subtitle**: "Learn shortcuts by doing" (contains "Learn" and "shortcuts")
- **Keyword Field**: Remaining keywords not in name/subtitle
- **Description**: Naturally incorporate all keywords

### 10.2 Competitor Keyword Targeting

- **"keycue"**: Capture users comparing shortcut tools (include in keyword field)
- **"cheatsheet"**: Capture users of discontinued CheatSheet (include in keyword field)
- **"mouseless"**: Capture users searching for the discontinued trainer (use in blog content)
- **"shortcutfoo"**: Capture users looking for alternatives (use in blog comparisons)

### 10.3 ASO Iteration Plan

**Month 1**: Launch with initial keywords, monitor impressions and conversions
**Month 2**: A/B test screenshots (different hero images, different captions)
**Month 3**: Refine keywords based on search impression data from App Store Connect
**Ongoing**: Update promotional text seasonally, refresh screenshots with new features

---

## 11. Post-Launch Operations

### 11.1 Crash Reporting & Monitoring

**v1.0 Approach** (Minimal):
- Rely on macOS built-in crash reporter (users can send crash reports to Apple)
- Add in-app crash log viewer (Settings > Help > Send Crash Report)
- Manual review of crash logs in `~/Library/Logs/DiagnosticReports/`

**v1.0.1+ Approach** (Recommended):
- Integrate **Sentry** (sentry.io) for crash reporting:
  - Free tier: 5K errors/month (sufficient for launch)
  - Swift SDK available
  - Opt-in: ask user for consent before enabling
  - No PII collected -- only crash stack traces and device info

**Alternative**: Firebase Crashlytics (free, but adds Google dependency)

**Monitoring Checklist (Daily, First 2 Weeks)**:
- [ ] Check crash reports (Sentry dashboard or manual logs)
- [ ] Check support email for bug reports
- [ ] Check Reddit/HN launch post comments for reported issues
- [ ] Review CPU/memory usage reports from beta testers
- [ ] Verify Sparkle appcast.xml is accessible

### 11.2 Support Infrastructure

**Support Email**: support@keyboardy.app

**Auto-Response**:

```
Subject: We received your message!

Thank you for contacting Keyboardy support.

We've received your message and will respond within 24-48 hours.

Common questions:

Q: How do I grant Accessibility permission?
A: Open System Settings > Privacy & Security > Accessibility,
   then toggle on Keyboardy.

Q: Why isn't Keyboardy detecting shortcuts in [app]?
A: Keyboardy reads shortcuts from standard macOS menu bars. Some
   apps (especially Electron-based or custom-menu apps) may not
   expose shortcuts through the Accessibility API.

Q: How do I activate my Pro license?
A: Open Keyboardy menu bar dropdown > Settings > License, then
   enter your license key.

For more help, visit: keyboardy.app/support

Best,
The Keyboardy Team
```

**FAQ Page** (keyboardy.app/support):

```
GETTING STARTED
- How do I install Keyboardy?
- How do I grant Accessibility permission?
- Why does Keyboardy need Accessibility access?
- How long until I see my first HUD notification?

USING KEYBOARDY
- How do I check my keyboard efficiency?
- How do I change when reminders appear?
- How do I disable tracking for a specific app?
- How do I reset my data?

PRO & LICENSING
- What does Pro include?
- How do I enter my license key?
- Can I use my license on multiple Macs?
- How do I get a refund?

TROUBLESHOOTING
- Keyboardy isn't detecting shortcuts in my app
- The HUD isn't appearing
- Keyboardy is using too much CPU
- I revoked Accessibility permission by accident
```

### 11.3 Update Cadence

**v1.0.1 -- Bug Fix** (1-2 weeks post-launch):
- Fix critical bugs reported by early users
- Performance improvements if needed
- No new features
- Push via Sparkle auto-update

**v1.0.2 -- Stabilization** (3-4 weeks post-launch):
- Additional bug fixes
- Accessibility improvements
- Minor UX polish based on user feedback

**v1.1.0 -- Feature Update** (6-8 weeks post-launch):
- Keyboard Efficiency Scorecard (detailed analytics dashboard)
- Web Leaderboard (anonymized profiles, shareable scores)
- Spaced Repetition (gentle reminders for forgotten shortcuts)
- Mac App Store submission (if Accessibility entitlements approved)
- Setapp distribution

**v1.2.0 -- Expansion** (12-16 weeks post-launch):
- Focused Learning Sessions
- Toolbar button mapping
- Export/Share efficiency reports
- Localization (German, Japanese, Chinese, Spanish)

### 11.4 Feature Roadmap Communication

**Publish a public roadmap** at keyboardy.app/roadmap:

```
SHIPPED
v1.0 - Dynamic shortcut discovery, behavioral learning, smart HUD,
       menu bar status, settings

IN PROGRESS
v1.1 - Efficiency scorecard, web leaderboard, spaced repetition,
       Mac App Store, Setapp

PLANNED
v1.2 - Learning sessions, toolbar tracking, export reports,
       localization
v2.0 - Team/enterprise features, cross-device sync (TBD)

CONSIDERING
- Custom shortcut creation
- Browser extension for web app shortcuts
- Apple Watch complication (efficiency %)
```

Use a tool like **Canny** (free tier), **GitHub Discussions**, or a simple static page. Let users vote on features.

---

## 12. Metrics & Success Criteria

### 12.1 Launch Success Metrics (First 30 Days)

| Metric | Target | Measurement |
|--------|--------|-------------|
| Downloads | 500-1,000 | Download count from CDN/hosting |
| Website visitors | 5,000-10,000 | Analytics (Plausible/Fathom -- privacy-friendly) |
| Download conversion | > 10% | Downloads / website visitors |
| Onboarding completion | > 80% | Users who grant Accessibility permission |
| Free-to-Pro conversion | > 3% | Pro licenses / total downloads |
| Paying users | 25-50 | Paddle/LemonSqueezy dashboard |
| Crash-free rate | > 99.5% | Crash reports / active users |
| Day 7 retention | > 40% | Users active 7 days after install |
| Day 30 retention | > 20% | Users active 30 days after install |
| App Store rating (v1.1) | > 4.5 stars | App Store Connect |
| HUD engagement | > 5 HUDs/user/day | Local analytics (opt-in aggregate) |
| Support response time | < 24 hours | Email timestamps |

### 12.2 Revenue Targets

| Timeframe | Target Revenue | Paying Users | ARPU |
|-----------|---------------|-------------|------|
| Month 1 | $750 - $1,500 | 25-50 | ~$30/yr |
| Month 3 | $3,750 - $7,500 | 125-250 | ~$30/yr |
| Month 6 | $7,500 - $15,000 | 250-500 | ~$30/yr |
| Year 1 | $60,000 - $150,000 | 2,000-5,000 | ~$30/yr |
| Year 3 | $450,000 - $900,000 | 15,000-30,000 | ~$30/yr |

### 12.3 Key Business Metrics (Ongoing)

**Acquisition**:
- Website traffic sources (organic, referral, direct)
- Download conversion rate per traffic source
- Cost per acquisition (if running paid ads in future)

**Activation**:
- Onboarding completion rate
- Time to first HUD notification
- Time to first keyboard shortcut usage improvement

**Engagement**:
- Daily Active Users (DAU)
- HUDs shown per user per day
- "Shortcuts learned" count (actions where mouse rate dropped below threshold)
- Menu bar icon click frequency

**Retention**:
- Day 1, 7, 30 retention
- Monthly active users trend
- Churn rate (Pro subscribers who cancel)

**Revenue**:
- Monthly Recurring Revenue (MRR)
- Annual Recurring Revenue (ARR)
- Lifetime Value (LTV) per customer
- Free-to-paid conversion rate
- Monthly vs. annual vs. lifetime split

### 12.4 Analytics Implementation (Privacy-Friendly)

**Website**: Use Plausible Analytics (plausible.io) or Fathom Analytics
- Privacy-friendly (no cookies, GDPR compliant)
- Tracks page views, referrers, and conversions
- No personal data collected

**App**: v1.0 has NO telemetry. Consider opt-in aggregate analytics in v1.1:
- Aggregate: total users, average efficiency score, most-taught shortcuts
- Opt-in only (ask user for consent in Settings)
- No PII, no individual tracking
- Consider TelemetryDeck (privacy-friendly analytics for Swift apps)

---

## 13. CI/CD Automation

### 13.1 Build & Release Script

Create a `scripts/release.sh` for the complete build-sign-notarize-dmg pipeline:

```bash
#!/bin/bash
set -euo pipefail

VERSION="${1:?Usage: release.sh <version>}"
APP_NAME="Keyboardy"
SCHEME="Keyboardy"
BUILD_DIR="./build"
DMG_DIR="./dist"
SIGNING_IDENTITY="Developer ID Application: [Your Name] ([Team ID])"
NOTARY_PROFILE="notary-profile"

echo "Building ${APP_NAME} v${VERSION}..."

# 1. Clean build directory
rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}" "${DMG_DIR}"

# 2. Build archive
xcodebuild archive \
  -scheme "${SCHEME}" \
  -archivePath "${BUILD_DIR}/${APP_NAME}.xcarchive" \
  -configuration Release \
  MARKETING_VERSION="${VERSION}"

# 3. Export app from archive
xcodebuild -exportArchive \
  -archivePath "${BUILD_DIR}/${APP_NAME}.xcarchive" \
  -exportPath "${BUILD_DIR}" \
  -exportOptionsPlist ExportOptions.plist

# 4. Sign the app
codesign --force --deep --options runtime \
  --sign "${SIGNING_IDENTITY}" \
  --timestamp \
  "${BUILD_DIR}/${APP_NAME}.app"

# 5. Verify signing
codesign --verify --deep --strict "${BUILD_DIR}/${APP_NAME}.app"
echo "Code signing verified."

# 6. Create DMG
create-dmg \
  --volname "${APP_NAME}" \
  --volicon "${BUILD_DIR}/${APP_NAME}.app/Contents/Resources/AppIcon.icns" \
  --background "assets/dmg-background.png" \
  --window-pos 200 120 \
  --window-size 660 400 \
  --icon-size 100 \
  --icon "${APP_NAME}.app" 180 190 \
  --hide-extension "${APP_NAME}.app" \
  --app-drop-link 480 190 \
  --no-internet-enable \
  "${DMG_DIR}/${APP_NAME}-${VERSION}.dmg" \
  "${BUILD_DIR}/${APP_NAME}.app"

# 7. Sign DMG
codesign --force --sign "${SIGNING_IDENTITY}" \
  "${DMG_DIR}/${APP_NAME}-${VERSION}.dmg"

# 8. Notarize DMG
echo "Submitting for notarization..."
xcrun notarytool submit "${DMG_DIR}/${APP_NAME}-${VERSION}.dmg" \
  --keychain-profile "${NOTARY_PROFILE}" \
  --wait

# 9. Staple notarization ticket
xcrun stapler staple "${DMG_DIR}/${APP_NAME}-${VERSION}.dmg"

# 10. Verify Gatekeeper
spctl --assess --type open \
  --context context:primary-signature \
  "${DMG_DIR}/${APP_NAME}-${VERSION}.dmg"

echo ""
echo "Release build complete!"
echo "DMG: ${DMG_DIR}/${APP_NAME}-${VERSION}.dmg"
echo ""
echo "Next steps:"
echo "  1. Test the DMG on a clean Mac"
echo "  2. Sign the update for Sparkle: ./bin/sign_update ${DMG_DIR}/${APP_NAME}-${VERSION}.dmg"
echo "  3. Update appcast.xml with new version entry"
echo "  4. Upload DMG to hosting"
echo "  5. Publish appcast.xml"
```

**ExportOptions.plist** (for non-App-Store distribution):

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>developer-id</string>
    <key>signingStyle</key>
    <string>automatic</string>
    <key>teamID</key>
    <string>TEAMID123</string>
</dict>
</plist>
```

### 13.2 GitHub Actions (Optional)

For automated builds on tag push:

```yaml
name: Build & Release

on:
  push:
    tags:
      - 'v*'

jobs:
  build:
    runs-on: macos-15

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Setup Xcode
        uses: maxim-lobanov/setup-xcode@v1
        with:
          xcode-version: '16.0'

      - name: Import Certificate
        env:
          CERTIFICATE_P12: ${{ secrets.DEVELOPER_ID_P12 }}
          CERTIFICATE_PASSWORD: ${{ secrets.DEVELOPER_ID_PASSWORD }}
        run: |
          echo "$CERTIFICATE_P12" | base64 --decode > certificate.p12
          security create-keychain -p "" build.keychain
          security default-keychain -s build.keychain
          security unlock-keychain -p "" build.keychain
          security import certificate.p12 -k build.keychain \
            -P "$CERTIFICATE_PASSWORD" -T /usr/bin/codesign
          security set-key-partition-list -S apple-tool:,apple: \
            -s -k "" build.keychain

      - name: Build, Sign, Notarize, DMG
        env:
          NOTARY_APPLE_ID: ${{ secrets.NOTARY_APPLE_ID }}
          NOTARY_TEAM_ID: ${{ secrets.NOTARY_TEAM_ID }}
          NOTARY_PASSWORD: ${{ secrets.NOTARY_PASSWORD }}
        run: |
          VERSION=${GITHUB_REF_NAME#v}
          bash scripts/release.sh "$VERSION"

      - name: Upload DMG as Release Asset
        uses: softprops/action-gh-release@v1
        with:
          files: dist/Keyboardy-*.dmg
        env:
          GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
```

**GitHub Secrets Required**:
- `DEVELOPER_ID_P12`: Base64-encoded Developer ID certificate (.p12)
- `DEVELOPER_ID_PASSWORD`: Password for .p12 file
- `NOTARY_APPLE_ID`: Apple ID for notarization
- `NOTARY_TEAM_ID`: Team ID
- `NOTARY_PASSWORD`: App-specific password for notarization

---

## 14. Gatekeeper Testing Protocol

Before every release, test the complete first-launch experience on a clean Mac (or a test user account):

### 14.1 Pre-Release Gatekeeper Test

1. **Download the DMG** from the actual hosting URL (not a local file)
2. **Mount the DMG**: Double-click the downloaded file
3. **Drag Keyboardy to Applications**: Standard install flow
4. **Launch Keyboardy from Applications**:
   - macOS should show: "[App Name] was downloaded from the Internet. Are you sure you want to open it?"
   - Should NOT show: "[App Name] can't be opened because Apple cannot check it for malicious software" (this means notarization failed)
   - Should NOT show: "[App Name] is from an unidentified developer" (this means code signing failed)
5. **Click Open**: App should launch normally
6. **Verify onboarding**: Accessibility permission request appears
7. **Grant Accessibility permission**: Navigate to System Settings as instructed
8. **Verify functionality**: Menu bar icon appears, shortcut scanning begins

### 14.2 Common Gatekeeper Issues

| Issue | Cause | Fix |
|-------|-------|-----|
| "Unidentified developer" | Not signed with Developer ID | Re-sign with correct certificate |
| "Cannot check for malicious software" | Not notarized | Submit for notarization |
| "Damaged and can't be opened" | Signing issue or quarantine | Re-sign, re-notarize, re-staple |
| App crashes on launch | Hardened Runtime issue | Check entitlements, test locally first |
| Sparkle update fails | Update not signed | Sign with Sparkle's sign_update tool |

### 14.3 Quarantine Attribute

When downloaded from the internet, macOS adds a quarantine attribute. Verify it's handled:

```bash
# Check quarantine attribute on downloaded DMG
xattr -l ~/Downloads/Keyboardy-1.0.0.dmg
# Should show: com.apple.quarantine

# After mounting and copying to Applications:
xattr -l /Applications/Keyboardy.app
# Quarantine attribute should still be present
# Gatekeeper checks it on first launch
```

---

## 15. Competitive Response Playbook

### 15.1 If KeyCue Adds Training Features

**Risk Level**: Medium-High (they have the dynamic discovery infrastructure)

**Response**:
- Emphasize behavioral learning depth (they'd be starting from scratch)
- Highlight personalization ("Keyboardy learns YOUR habits over months")
- Compete on UX (modern SwiftUI vs. their legacy AppKit)
- Offer migration path for KeyCue users
- Price advantage: our $29.99/yr vs their $39.99 + $19.99/yr

### 15.2 If Apple Adds Native Shortcut Training

**Risk Level**: Low (Apple rarely builds niche utilities like this)

**Response**:
- Differentiate on depth and customization
- Apple's version would likely be basic (like Screen Time vs. dedicated trackers)
- Emphasize power-user features Apple won't build
- Position as "the power user's shortcut coach"

### 15.3 If a New Competitor Enters

**Risk Level**: Medium

**Response**:
- Behavioral data moat: users who have months of data won't easily switch
- First-mover advantage in "keyboard coach" category
- Web leaderboard (v1.1) creates community lock-in
- Continue rapid feature iteration

---

## 16. Legal & Compliance

### 16.1 Terms of Service

Host at: `https://keyboardy.app/terms`

Cover:
- License grant (personal, non-commercial use for free tier; commercial for Pro)
- Acceptable use
- License key sharing prohibition
- Disclaimer of warranties
- Limitation of liability
- Refund policy (30-day money-back guarantee)
- Governing law

### 16.2 Third-Party Licenses

Include in the app (Settings > About > Open Source Licenses):

| Library | License | Usage |
|---------|---------|-------|
| Sparkle | MIT | Auto-update framework |
| [Paddle SDK / LemonSqueezy SDK] | [Their license] | License validation |

### 16.3 Trademark

- Consider registering "Keyboardy" as a trademark (USPTO, ~$250-$350 per class)
- Ensure no existing trademarks conflict (search USPTO TESS database)
- Register the domain early

### 16.4 GDPR / CCPA Compliance

**GDPR** (EU users):
- All data stored locally -- no data processing on our servers
- No personal data collected (except email for license purchase, handled by Paddle/LemonSqueezy)
- Privacy policy clearly states data practices
- User can delete all data at any time (Settings > Reset Data)
- No consent banner needed (no cookies, no tracking on website if using Plausible)

**CCPA** (California users):
- Same as above -- no personal data sold or shared
- "Do Not Sell My Personal Information" not applicable (we don't sell data)

---

## 17. Release Timeline Template

**Week -8 to -6: Core Development**
- [ ] Shortcut Sniffer implemented and tested
- [ ] Behavior Tracker implemented and tested
- [ ] Smart HUD implemented and tested
- [ ] Threshold Logic Engine implemented and tested

**Week -5 to -4: Feature Completion**
- [ ] Menu Bar Status implemented
- [ ] Settings window implemented
- [ ] Onboarding flow implemented
- [ ] Free/Pro gating implemented
- [ ] Sparkle integration
- [ ] License key system integration

**Week -3: Testing & Polish**
- [ ] Full integration testing
- [ ] Performance optimization (CPU, memory, battery)
- [ ] Edge case handling
- [ ] Accessibility testing (VoiceOver, keyboard nav)
- [ ] Code signing and notarization pipeline verified
- [ ] DMG creation pipeline verified

**Week -2: Beta**
- [ ] Beta DMG distributed to 20-50 testers
- [ ] Feedback collected daily
- [ ] P0/P1 bugs fixed
- [ ] Gatekeeper testing on clean Mac
- [ ] Website and landing page finalized

**Week -1: Pre-Launch**
- [ ] Final build signed, notarized, stapled
- [ ] DMG uploaded to hosting
- [ ] Appcast.xml published
- [ ] Pricing page live with payment provider
- [ ] All launch posts drafted and ready
- [ ] Press kit prepared and sent to bloggers
- [ ] Email list notified of upcoming launch

**Day 0: Launch**
- [ ] Download link verified
- [ ] Launch posts published (HN, Reddit, PH, Twitter/X)
- [ ] Email announcement sent
- [ ] Monitor everything

**Week 1-2: Stabilization**
- [ ] Daily monitoring (crashes, feedback, reviews)
- [ ] v1.0.1 bug fix if needed
- [ ] Engage with all user feedback
- [ ] Write first blog post about launch experience

**Week 3-4: Growth**
- [ ] Content marketing (blog posts, Twitter/X engagement)
- [ ] Press outreach follow-ups
- [ ] Analyze metrics (downloads, conversions, retention)
- [ ] Begin v1.1 development planning

---

## 18. Press Kit

### 18.1 Press Kit Contents

Host at: `https://keyboardy.app/press`

**Contents**:

```
keyboardy-press-kit/
  README.txt               -- Overview and contact info
  icon/
    keyboardy-icon-1024.png  -- App icon, 1024x1024
    keyboardy-icon-512.png   -- App icon, 512x512
    keyboardy-icon-256.png   -- App icon, 256x256
    keyboardy-icon.svg       -- App icon, vector
  screenshots/
    hero-hud.png             -- Main screenshot: HUD in action
    menu-bar.png             -- Menu bar dropdown
    settings.png             -- Settings window
    apps-list.png            -- Per-app tracking
  one-pager.pdf              -- Single-page overview (print-friendly)
  fact-sheet.txt             -- Key facts, features, pricing
```

### 18.2 Fact Sheet

```
KEYBOARDY -- FACT SHEET

What:       macOS menu bar app that teaches keyboard shortcuts by
            learning your individual mouse vs. keyboard habits

Tagline:    "Your keyboard coach -- learns your habits, teaches
            what matters"

Category:   Productivity / Developer Tools

Platform:   macOS 14.0 Sonoma+

Developer:  [Your Name]

Website:    keyboardy.app

Pricing:    Free (3 apps) / Pro $4.99/mo / $29.99/yr / $49.99 lifetime

Key Stats:
  - Reads shortcuts from any app's menu bar in real time
  - Tracks individual mouse vs. keyboard habits
  - Shows smart reminders only when data supports it
  - All data stays on user's Mac (no cloud, no tracking)
  - <2% CPU, <50MB memory
  - Native Swift app (no Electron)

Contact:    press@keyboardy.app
```

---

## 19. Post-Launch Update Workflow

### 19.1 Sparkle Update Release Process

For each new version after 1.0.0:

```bash
# 1. Build, sign, notarize, create DMG (use release.sh)
bash scripts/release.sh 1.0.1

# 2. Sign the DMG for Sparkle
./Sparkle/bin/sign_update dist/Keyboardy-1.0.1.dmg
# Output: sparkle:edSignature="..." length="..."

# 3. Get file size
ls -la dist/Keyboardy-1.0.1.dmg

# 4. Update appcast.xml: add new <item> at the top of <channel>
# (See Section 1.4 for appcast format)

# 5. Create release notes HTML page
# https://keyboardy.app/release-notes/1.0.1.html

# 6. Upload DMG to hosting
# 7. Upload updated appcast.xml to hosting
# 8. Verify: Sparkle in existing app detects and offers the update
```

### 19.2 Release Notes Template

```html
<!-- release-notes/1.0.1.html -->
<html>
<body>
<h2>Keyboardy 1.0.1</h2>
<h3>Bug Fixes</h3>
<ul>
  <li>Fixed crash when scanning apps with dynamic menu structures</li>
  <li>Improved HUD positioning on multi-monitor setups</li>
  <li>Fixed menu bar icon not updating after app switch</li>
</ul>
<h3>Improvements</h3>
<ul>
  <li>Reduced background CPU usage by 15%</li>
  <li>Faster menu bar scanning for apps with many menus</li>
</ul>
<p>Questions? <a href="mailto:support@keyboardy.app">
  support@keyboardy.app</a></p>
</body>
</html>
```

---

## 20. Appendix: Resources

### 20.1 Official Apple Resources

- [Developer ID and Notarization](https://developer.apple.com/developer-id/)
- [Notarizing macOS Software Before Distribution](https://developer.apple.com/documentation/security/notarizing_macos_software_before_distribution)
- [Hardened Runtime](https://developer.apple.com/documentation/security/hardened_runtime)
- [Distributing Outside the Mac App Store](https://developer.apple.com/documentation/xcode/distributing-your-app-to-registered-devices)
- [Privacy Manifest Files](https://developer.apple.com/documentation/bundleresources/privacy_manifest_files)
- [App Store Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (for v1.1)
- [Human Interface Guidelines -- macOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos)

### 20.2 Tools

**Build & Distribution**:
- [create-dmg](https://github.com/create-dmg/create-dmg) -- DMG creation tool
- [Sparkle](https://sparkle-project.org) -- Auto-update framework
- [xcrun notarytool](https://developer.apple.com/documentation/security/notarizing_macos_software_before_distribution) -- Apple notarization CLI

**Payment & Licensing**:
- [Paddle](https://paddle.com) -- Payment + license management (merchant of record)
- [LemonSqueezy](https://lemonsqueezy.com) -- Payment + license management (merchant of record)
- [Gumroad](https://gumroad.com) -- Simple payment processing

**Analytics (Privacy-Friendly)**:
- [Plausible](https://plausible.io) -- Privacy-friendly web analytics
- [Fathom](https://usefathom.com) -- Privacy-friendly web analytics
- [TelemetryDeck](https://telemetrydeck.com) -- Privacy-friendly app analytics (Swift SDK)

**Crash Reporting**:
- [Sentry](https://sentry.io) -- Error monitoring (Swift SDK, free tier)
- [Firebase Crashlytics](https://firebase.google.com/products/crashlytics) -- Free crash reporting

**Marketing**:
- [Product Hunt](https://producthunt.com) -- Launch platform
- [Indie Hackers](https://indiehackers.com) -- Community + growth sharing

### 20.3 Communities

- [r/macapps](https://reddit.com/r/macapps) -- Mac app discovery and reviews
- [r/macdev](https://reddit.com/r/macdev) -- macOS development
- [r/productivity](https://reddit.com/r/productivity) -- Productivity enthusiasts
- [Hacker News](https://news.ycombinator.com) -- Developer community
- [Indie Hackers](https://indiehackers.com) -- Indie developer community
- [Mac developer Twitter/X](https://twitter.com) -- #MacApps #SwiftUI #IndieDevHour

### 20.4 Reference: Mac Apps with Similar Distribution

Apps that distribute via direct download with Sparkle updates (as reference for best practices):

| App | Distribution | Pricing Model | Updates |
|-----|-------------|---------------|---------|
| KeyCue | Direct + Setapp | Perpetual + subscription | Sparkle |
| Homerow | Direct | Perpetual | Sparkle |
| Bartender | Direct + Setapp | Perpetual | Sparkle |
| CleanShot X | Direct + Setapp | Perpetual | Sparkle |
| Raycast | Direct | Freemium | Custom updater |
| Sketch | Direct | Subscription | Sparkle |

---

**Document History**:

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0.0 | 2026-02-20 | Release Manager AI | Initial release specification created -- tailored for direct-download macOS distribution |
