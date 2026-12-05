---
title: Tweaks
weight: 4
prev: /userguide/application/
next: /userguide/features/
---

{{< image src="images/tweaks-tab-new" alt="Image of Tweaks Tab" >}}

Use the Tweaks tab to apply recommended Windows changes, review optional presets, and adjust a few supporting settings such as DNS and power plans. Start with a preset unless you already know which individual tweaks you want.

### Recommended Selections
Use the quick-selection buttons at the top of the Tweaks tab to speed up setup:

* **Standard**: Selects the recommended baseline set of tweaks for most users.
* **Minimal**: Selects a smaller, lower-impact set of common tweaks.
* **Advanced**: Selects a focused set of safer advanced tweaks. This preset intentionally skips restore point creation and cleanup tasks to avoid a long runtime.
* **Clear**: Clears all currently selected tweaks.
* **Get Installed Tweaks**: Best-effort detection for tweaks already applied to your system.

### Run Tweaks
* **Open the Tweaks tab**: Navigate to the **Tweaks** tab in the application.
* **Select Tweaks**: Choose the tweaks you want to apply. You can use the presets available at the top for convenience.
* **Run Tweaks**: After selecting the desired tweaks, click **Run Tweaks** at the bottom of the screen.

> [!NOTE]
> To see what each preset includes, view [preset.json](https://github.com/ZuanCrisp/Windows-Utility/blob/master/config/preset.json).

> [!IMPORTANT]
> Some tweaks take effect immediately, while others may require Explorer to restart, a sign-out, or a full reboot.

### Undo Tweaks
* **Open the Tweaks tab**: Go to the **Tweaks** tab located next to **Install**.
* **Select Tweaks to Remove**: Choose the tweaks you want to disable or remove.
* **Undo Tweaks**: Click **Undo Selected Tweaks** at the bottom of the screen to apply the changes.

### AppX Packages

Open **AppX Removal** from the Tweaks tab to manage the listed Windows apps. Select one or more packages, then choose **Install Selected** or **Remove Selected**.

When installing a selected package, WinUtil first registers an existing local `AppxManifest.xml`. If no usable local manifest remains, WinUtil installs the package from the Microsoft Store through WinGet when a Store product ID is available.

During AppX installation or removal, the window-level progress bar shows the current package, completed package count, and overall progress. The Windows taskbar also reflects progress and the final success or failure state.

### Essential Tweaks
Essential Tweaks are the safest starting point for most systems. They focus on lower-risk changes that improve usability, reduce noise, and avoid the more invasive changes found in advanced options.

**Deep Clean - Run** empties GPU shader caches, the Windows Update download cache, crash dumps, Prefetch, and the cache folders of Chrome, Edge, Brave, and Firefox. Cookies, history, and passwords are kept. Deleted cache files cannot be restored, but Windows, drivers, and browsers rebuild them automatically. Close your browsers first for a complete clean.

### Advanced Tweaks (CAUTION)
Advanced Tweaks are for users who understand the side effects of deeper Windows changes. Create a restore point first, review each item, and avoid treating the full advanced list as a one-click baseline.

* **Take Ownership Context Menu - Enable**: Adds **Take Ownership** to the right-click menu for files and folders. Undo removes the menu entry; ownership that was already taken stays as it is.
* **Network Latency - Optimize**: Disables Nagle's algorithm on every network interface and turns off multimedia network throttling. Undo returns both to the Windows defaults.
* **Dynamic Tick - Disable**: Keeps the Windows timer tick regular, which can lower timer latency in games but uses slightly more power. If BitLocker is on, WinUtil suspends it until the next restart so the boot change does not ask for the recovery key. Requires a restart; undo restores the Windows default.

### O&O ShutUp10++
[O&O ShutUp10++](https://www.oo-software.com/en/shutup10) can be launched from WinUtil with one click. It is a free privacy tool for Windows that helps users manage telemetry, update behavior, and app permission settings.

{{< youtube id=3HvNr8eMcv0 loading=lazy >}}


### DNS

Use the DNS section to switch both IPv4 and IPv6 DNS providers without editing adapter settings manually. Choose the option that best matches your priority: speed, filtering, or privacy.

* **Default**: Leaves the current DNS settings unchanged.
* **DHCP**: Automatically acquires DNS settings from the DHCP server.
* [**Google**](https://developers.google.com/speed/public-dns?hl=en): A reliable and fast DNS service provided by Google.
* [**Cloudflare**](https://developers.cloudflare.com/1.1.1.1/): Known for speed and privacy, Cloudflare DNS is a popular choice for enhancing internet performance.
* [**Cloudflare_Malware**](https://developers.cloudflare.com/1.1.1.1/setup/#:~:text=Use%20the%20following%20DNS%20resolvers%20to%20block%20malicious%20content%3A): Provides additional protection by blocking malware sites.
* [**Cloudflare_Malware_Adult**](https://developers.cloudflare.com/1.1.1.1/setup/#:~:text=Use%20the%20following%20DNS%20resolvers%20to%20block%20malware%20and%20adult%20content%3A): Blocks both malware and adult content, offering more comprehensive filtering.
* [**Open_DNS**](https://www.opendns.com/setupguide/#familyshield): Offers customizable filtering and enhanced security features.
* [**Quad9**](https://quad9.net/): Focuses on security by blocking known malicious domains.
* [**AdGuard_Ads_Trackers**](https://adguard-dns.io/en/welcome.html): AdGuard DNS blocks ads, trackers, and other unwanted DNS requests. Visit the website and sign in for a dashboard, statistics, and additional server-side customization.
* [**AdGuard_Ads_Trackers_Malware_Adult**](https://adguard-dns.io/en/welcome.html): AdGuard DNS blocks ads, trackers, malware, and adult content, and enables Safe Search and Safe Mode where possible.
* [**CleanBrowsing_Family**](https://cleanbrowsing.org/filters/): Blocks adult content, proxies and VPNs used to bypass filters, and mixed-content sites, and enforces Safe Search.
* [**CleanBrowsing_Adult**](https://cleanbrowsing.org/filters/): Blocks adult content and malicious domains while leaving other sites open.

Mullvad options are also available, with combinations of ads, trackers, malware, social media, adult content, and gambling filtering. These options require Windows DNS over HTTPS (DoH) support; WinUtil stops the DNS change if secure setup fails. Other providers with a DoH template attempt encrypted DNS on supported systems and can fall back to plain DNS when setup fails. **DHCP** resets both IPv4 and IPv6 DNS and removes the adapter's DoH settings.

If DNS setup fails, the tweaks workflow reports the failure and stops before applying the selected tweaks.

### Customize Preferences

Use Customize Preferences for smaller visual and behavior changes that do not fit the main tweak presets.

**Multiplane Overlay** offers **Enabled**, **Disabled (Compatibility)**, and **Fully Disabled**. The compatibility option sets `OverlayTestMode=5`; full disable also sets `DisableOverlays=1`. Enabled removes these overrides. Changes apply when you select a state, and a failed write attempts to restore the previous registry values. A custom registry combination is shown as unknown until you choose a supported state.

### Performance Plans

Use Performance Plans to enable or remove the Ultimate Performance power profile.

#### Add and activate the Ultimate Performance Profile:
* Enables and activates the Ultimate Performance Profile to enhance system performance by minimizing latency and increasing efficiency.
#### Remove Ultimate Performance Profile:
* Deactivates the Ultimate Performance Profile, changing the system to the Balanced Profile.
