# Privacy Policy for Where Am I?

**Effective Date:** December 16, 2026  
**Developer:** Vinod Kumar Kayartaya  
**Contact:** [vinod@vinod.co](mailto:vinod@vinod.co)  
**Website:** [https://vinod.co](https://vinod.co)

---

## 1. Overview

**Where Am I?** is a mobile application designed to help you identify your current locality and discover nearby places without requiring any user account or login. Your privacy is central to how the app works.

## 2. Information We Access and How It Is Used

### Location Data (GPS)
- When you tap **"Where Am I?"**, the app requests access to your device's GPS location (`ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION`).
- Your coordinates are used **only in real time** when you initiate a lookup to:
  1. Resolve your closest locality name, address, and any containing venue (such as an office, mall, building, or park).
  2. Discover nearby places (such as temples, medical shops, hospitals, hotels, restaurants, shops, and tourist spots).
- The app does **not** track your location in the background.

### Third-Party Services Used for Lookups
To convert GPS coordinates into locality names and nearby place lists, the app sends your coordinates over HTTPS to:
- **OpenStreetMap Nominatim** & **Overpass API** (OpenStreetMap contributors)
- **Wikipedia GeoSearch API** (Wikimedia Foundation)

No personal identifiers, device IDs, or user accounts are attached to these requests.

### Navigation & Sharing
- Tapping a nearby place opens **Google Maps** (or your default maps app) with directions to that place's coordinates.
- Tapping **"Share My Location"** opens your device's native share sheet so you can share your location message and Google Maps link with apps of your choice (such as WhatsApp). Sharing is strictly user-initiated.

## 3. Data Storage and Retention

- **No Developer Servers:** We do not operate any backend servers and we do not collect, store, or sell your personal data or location history.
- **On-Device History Only:** Your search history (locality name, address, coordinates, timestamp, and nearby places) is stored **locally on your phone** using device storage (`SharedPreferences`).
- **Full User Control:** You can view, delete individual entries, delete multiple selected entries, or clear your entire search history at any time from the **Search History** screen in the app menu. Uninstalling the app also removes all locally stored history.

## 4. Children's Privacy

**Where Am I?** does not knowingly collect personal information from anyone, including children under the age of 13.

## 5. Changes to This Privacy Policy

We may update this Privacy Policy from time to time. Any changes will be reflected by updating the effective date at the top of this document.

## 6. Contact

If you have any questions about this Privacy Policy, please contact:

- **Developer:** Vinod Kumar Kayartaya
- **Email:** [vinod@vinod.co](mailto:vinod@vinod.co)
- **Website:** [https://vinod.co](https://vinod.co)
