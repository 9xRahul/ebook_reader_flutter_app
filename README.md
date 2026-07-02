# Libiris - Flutter Application

## Project Overview
Libiris is a modern, full-stack Ebook Reader application that allows users to upload, manage, search, and read PDF and EPUB files seamlessly. This repository contains the **Flutter frontend** which provides a beautiful, dark-themed UI for reading books, managing favorites, and interacting with the Rails backend API.

## Tech Stack
* **Frontend Framework:** Flutter & Dart
* **State Management:** BLoC (Business Logic Component)
* **File Rendering:** Syncfusion Flutter PDFViewer & Epub_View
* **Local Storage:** Shared Preferences (Bookmarks & Reading States)
* **Backend:** Ruby on Rails API (MongoDB + Cloudinary)

## Setup Instructions
1. Ensure you have the **Flutter SDK** installed and configured on your system.
2. Clone this repository and navigate to the root directory.
3. Run the following command to download all necessary Dart packages:
   ```bash
   flutter pub get
   ```

## How to run Flutter app
The app includes dynamic device detection (using `device_info_plus`) to automatically route API requests to the correct local environment.
1. Start your local Rails backend.
2. Connect your Android Emulator or Physical Device.
3. If using a **physical device**, you must tunnel the port over USB by running:
   ```bash
   adb reverse tcp:3000 tcp:3000
   ```
4. Start the application:
   ```bash
   flutter run
   ```

## How to run backend
1. Navigate to the companion Rails repository (`backend`).
2. Run `bundle install`.
3. Start the server on your local network:
   ```bash
   rails s -b 0.0.0.0 -p 3000
   ```

## How to run tests
To execute the frontend widget and unit test suite, run:
```bash
flutter test
```

## API Overview
The Flutter app interacts with the backend Rails API located at `http://10.0.2.2:3000/api` (Emulator) or `http://127.0.0.1:3000/api` (Physical Device).
* **Upload:** Sends `multipart/form-data` containing the book file and cover image.
* **Fetch:** Retrieves a JSON array of books containing Cloudinary CDN URLs for fast remote loading.
* **Search:** Sends query parameters to the backend to filter results in real-time.

## Known Limitations
* **EPUB Page Jumping:** Because EPUB files dynamically reflow text based on screen size and font choices, jumping to a specific absolute "page number" is not natively supported like it is for PDFs.
* **Offline Mode:** While books can be downloaded, the app currently requires an initial network connection to fetch the library list from the backend database.

## AI Tools Used and How They Were Used
This project was developed with the assistance of **DeepMind's Agentic Coding Assistant (Antigravity)**. The AI was used to:
1. **UI/UX Design:** Build a premium, glassmorphic dark-theme UI with custom gradients, empty states, and dynamic search overlays.
2. **State Management:** Implement the BLoC pattern for robust state handling across the network, loading, and error states.
3. **Logic Debugging:** Fix complex UI state bugs (e.g., separating global search empty states from local category empty states).
4. **Integration:** seamlessly integrate PDF/EPUB rendering engines and handle multipart file uploads via the `dio` package.
