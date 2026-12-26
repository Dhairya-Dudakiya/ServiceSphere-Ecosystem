<div align="center">

# ServiceSphere

### Book trusted local pros. Compare live quotes. Pay with confidence.

A production **Flutter & Firebase** hyperlocal home services marketplace connecting homeowners, verified local technicians, and platform operations in real time — live in **Rajkot, Gujarat**.

<br />

[![Get Customer App on Google Play](https://img.shields.io/badge/Google_Play-Customer_App_%E2%80%A2_LIVE-00C853?style=for-the-badge&logo=google-play&logoColor=white)](https://play.google.com/store/apps/details?id=com.servicesphere.user)
&nbsp;&nbsp;
[![Get Partner App on Google Play](https://img.shields.io/badge/Google_Play-Partner_App_%E2%80%A2_LIVE-1B5E20?style=for-the-badge&logo=google-play&logoColor=white)](https://play.google.com/store/apps/details?id=com.servicesphere.agent)

<br />

![Flutter](https://img.shields.io/badge/Flutter-3.44%2B-02569B?style=flat-square&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?style=flat-square&logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-Firestore_%7C_Functions_%7C_FCM-FFCA28?style=flat-square&logo=firebase&logoColor=black)
![Razorpay](https://img.shields.io/badge/Payments-Razorpay_%2B_Cash-0C2451?style=flat-square&logo=razorpay&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-6f42c1?style=flat-square)

</div>

---

## Live on Google Play

> [!TIP]
> **Both consumer and technician apps are published on the Google Play Store:**
> - **For Homeowners (`servicesphere`):** Need a plumber, electrician, cleaner, or AC technician? [**Install the Customer App**](https://play.google.com/store/apps/details?id=com.servicesphere.user)
> - **For Service Professionals (`servicesphereagent`):** Looking for nearby jobs with zero middlemen? [**Install the Partner App**](https://play.google.com/store/apps/details?id=com.servicesphere.agent)

| Verified Technicians | Transparent Multi-Quote Bidding | Double-OTP Protection | Pay After Work |
| :---: | :---: | :---: | :---: |
| PAN & Aadhaar KYC reviewed in the Admin Command Center | Compare competing quotes from nearby pros within 5 km | 6-digit Start & Completion OTPs verify every visit | Review work-proof photos, then pay via Razorpay or Cash |

---

## App Tour

### Customer App (`servicesphere`) — *Book, Compare & Verify*

| Home & Service Categories | Pin-Drop Job Booking | Compare Agent Quotes |
| :---: | :---: | :---: |
| <img src="screenshots/customer_home.jpeg" alt="Customer Home Screen" width="220" /> | <img src="screenshots/customer_booking.jpeg" alt="Book a Service" width="220" /> | <img src="screenshots/customer_quotes.jpeg" alt="Compare Agent Quotes" width="220" /> |

| Start OTP & Direct Comms | Online & Cash Checkout | Real-Time Notifications |
| :---: | :---: | :---: |
| <img src="screenshots/customer_otp.jpeg" alt="Start OTP Verification" width="220" /> | <img src="screenshots/customer_payment.jpeg" alt="Online and Cash Payment" width="220" /> | <img src="screenshots/customer_notifications.jpeg" alt="Notifications" width="220" /> |

### Partner App (`servicesphereagent`) — *Bid, Deliver & Earn*

| Partner Dashboard | Nearby Job Marketplace | Job Details & Quoting |
| :---: | :---: | :---: |
| <img src="screenshots/partner_home.jpeg" alt="Partner Dashboard" width="220" /> | <img src="screenshots/partner_marketplace.jpeg" alt="Nearby Job Marketplace" width="220" /> | <img src="screenshots/partner_job_details.jpeg" alt="Job Details and Quote Price" width="220" /> |

| Work Proof & Payment Request | Wallet & Razorpay Recharge | Profile Strength & KYC |
| :---: | :---: | :---: |
| <img src="screenshots/partner_work_proof.jpeg" alt="Work Proof and Payment Request" width="220" /> | <img src="screenshots/partner_wallet.jpeg" alt="Partner Wallet" width="220" /> | <img src="screenshots/partner_profile.jpeg" alt="Partner Profile Strength" width="220" /> |

### Admin Panel (`servicespherehq`) — *Monitor, Verify & Settle*

| Live Command Center & Revenue Chart | Pending Agent KYC Approvals |
| :---: | :---: |
| <img src="screenshots/admin_dashboard.jpeg" alt="Admin Command Center" width="220" /> | <img src="screenshots/admin_kyc.jpeg" alt="Pending Agent KYC Approvals" width="220" /> |

---

## Real-Time Workflow

| Step | Actor | Action |
| :---: | :--- | :--- |
| **1** | **Customer** | Selects a category, schedules a slot, and drops a map pin to post a request. |
| **2** | **Nearby Partners** | Verified pros within a **5 km** radius receive the live broadcast and submit price quotes. |
| **3** | **Customer** | Compares incoming quotes and ratings side by side, then accepts the best pro. |
| **4** | **Partner** | Navigates to the address and verifies the customer's **6-digit Start OTP** to begin work. |
| **5** | **Partner & Customer** | Partner uploads after-work proof photos; customer pays via **Razorpay** or **Cash**. |
| **6** | **Admin HQ** | Tracks live revenue, 10% commission ledger, and processes UPI/bank payouts atomically. |

---

## The 3-App Ecosystem

ServiceSphere runs as a unified monorepo backed by **Cloud Firestore**, **Cloud Functions**, and **Firebase Cloud Messaging**.

| Module | Audience | Status | Highlights |
| :--- | :--- | :---: | :--- |
| **`servicesphere`** | Customers | **Live** | Live catalog, pin-drop requests, quote bidding, OTP security, call/chat, checkout |
| **`servicesphereagent`** | Technicians | **Live** | Online toggle, 5 km marketplace, bidding, map navigation, work proof, wallet & payouts |
| **`servicespherehq`** | Operations | **Internal** | Live revenue trajectory (`fl_chart`), PAN/Aadhaar KYC queue, atomic payout settlements |

<details>
<summary><b>Explore Customer App Features (<code>servicesphere</code>)</b></summary>

- **Dynamic Service Catalog & Search:** Plumbing, Cleaning, Electrical, Painting, Appliance, Carpentry, and AC Repair synced live from Firestore.
- **Pin-Drop Booking:** Schedule date/time, describe the task, and drop a map pin so nearby pros see exact distance and directions.
- **Multi-Quote Bidding:** Compare competing quotes and ratings side by side with one-tap **Accept** or **Decline**.
- **Verified Experts Directory:** Browse KYC-verified professionals by category, read reviews, and request directly.
- **Double-OTP & Direct Comms:** 6-digit Start and Completion OTPs with direct in-app call and chat once an agent is assigned.
- **Flexible Checkout & History:** Pay via **Razorpay** (Test Mode) or **Cash**, track Active / Completed / Cancelled jobs, use one-tap **Book Again**, and receive deep-linked push alerts.

</details>

<details>
<summary><b>Explore Partner App Features (<code>servicesphereagent</code>)</b></summary>

- **Dashboard & Availability:** Real-time **Online / Offline** switch, total earnings, active/completed job stats, rating summary, and live opportunities feed.
- **5 km Job Marketplace:** Distance-filtered broadcast jobs via `geolocator` with category chips and live distance badges.
- **Bidding & Navigation:** Review job schedule, description, and customer address with one-tap map directions before quoting.
- **Work Proof & Payment Requests:** Call or chat with the customer, upload after-work completion photos, and trigger **Request Payment**.
- **Wallet & Withdrawals:** Razorpay wallet recharge (`Add Money`), transaction history, cash-job commission tracking, and UPI/bank withdrawal requests (`PENDING` / `PAID` / `REJECTED`).
- **Profile Strength & KYC:** Visual completion progress bar and real-time verification status.

</details>

<details>
<summary><b>Explore Admin Panel Features (<code>servicespherehq</code>)</b></summary>

- **Live Command Center:** Real-time `SYSTEM LIVE` dashboard tracking Total Revenue, Active Jobs, Pending Agents, Total Agents, and an interactive **Revenue Trajectory** chart (`fl_chart`).
- **KYC Approval Queue:** Review PAN Card and Aadhaar Card submissions with instant **Approve** or **Reject** controls.
- **Atomic Payouts & Catalog Control:** Process agent withdrawal approvals with atomic reject-and-refund Firestore transactions, manual wallet recharges, dynamic service categories, and live promo banners.

</details>

---

## Tech Stack

| Layer | Technologies |
| :--- | :--- |
| **Mobile Apps** | ![Flutter](https://img.shields.io/badge/-Flutter-02569B?style=flat-square&logo=flutter&logoColor=white) ![Dart](https://img.shields.io/badge/-Dart-0175C2?style=flat-square&logo=dart&logoColor=white) Material Design 3 |
| **Backend & Real-Time** | ![Firestore](https://img.shields.io/badge/-Cloud_Firestore-FFCA28?style=flat-square&logo=firebase&logoColor=black) ![Cloud Functions](https://img.shields.io/badge/-Cloud_Functions-FFCA28?style=flat-square&logo=firebase&logoColor=black) ![Storage](https://img.shields.io/badge/-Firebase_Storage-FFCA28?style=flat-square&logo=firebase&logoColor=black) |
| **Auth & Alerts** | Firebase Auth (Email OTP, Google Sign-In) · Firebase Cloud Messaging (`firebase_messaging`, `flutter_local_notifications`) |
| **Maps & Geolocation** | `flutter_map` (`latlong2`) · `geolocator` · `geocoding` |
| **Payments & Charts** | `razorpay_flutter` (Sandbox / Test Mode) + Cash · `fl_chart` |

---

## Roadmap

- [ ] **Upgraded Customer Home:** Live location bar, promotional offer carousel, and "Popular Services" cards with starting prices
- [ ] **Live Booking Stepper:** Visual progress tracker from *Requested* to *Completed*
- [ ] **Richer Quote Cards:** Show partner distance, arrival ETA, and completed job count on every quote
- [ ] **Regional Languages:** Gujarati and Hindi UI support for customers and local technicians
- [ ] **WhatsApp Referral Flow:** One-tap neighbor invites and shareable verified technician profiles

---

<div align="center">

### Built by **Dhairya Dudakiya**

[![LinkedIn](https://img.shields.io/badge/-LinkedIn-0A66C2?style=flat-square&logo=linkedin&logoColor=white)](https://www.linkedin.com/in/dhairya-dudakiya)
[![GitHub](https://img.shields.io/badge/-GitHub-181717?style=flat-square&logo=github&logoColor=white)](https://github.com/Dhairya-Dudakiya)
[![Email](https://img.shields.io/badge/-Email-EA4335?style=flat-square&logo=gmail&logoColor=white)](mailto:dhairyadudakiya52056@gmail.com)

<br />

*If you find ServiceSphere useful, consider giving the repo a star!*

</div>
