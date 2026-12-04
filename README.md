# pangilinan_advmobprogAY2627

Advanced Mobile Programming laboratory activities — Vince Erol P. Pangilinan.
The Flutter project lives in `pangilinan_advmobprog/`.

## Lab Activity 1: Ephemeral vs. App State — discussion

**State management** in Flutter is how an app stores data that can change over time and how it tells the UI to rebuild when that data changes.

**Ephemeral (local) state** belongs to a single widget. In this activity the counter on `CounterScreen` is ephemeral: the value lives in `_CounterScreenState`, it is changed with `setState()`, and only that widget rebuilds. No other screen needs it, and it disappears when the State object is disposed.

**App state** is shared across many parts of the app and lives longer. The dark/light theme is app state: it is stored in `ThemeModel` (a `ChangeNotifier`), provided at the top of the tree with `ChangeNotifierProvider`, and read with `Provider.of<ThemeModel>(context)`. Toggling the switch on `ThemeToggleScreen` calls `notifyListeners()`, which rebuilds `MyApp` and every listening screen, so the counter screen also changes theme.

**setState vs. Provider**

| | `setState` | `Provider` |
|---|---|---|
| Scope | One widget and its children | Any widget below the provider |
| Where the data lives | Inside a `State` object | Inside a separate model class (`ChangeNotifier`) |
| How the UI updates | `setState()` rebuilds that widget | `notifyListeners()` rebuilds every listener |
| Best for | UI-only values (counters, text-field input, animation flags) | Values many screens need (theme, logged-in user, cart) |
| Drawback | Data must be passed manually through constructors to share it | A bit more setup (model class + provider) |

Rule of thumb: start with `setState` for local UI values, and move a value into a Provider model as soon as more than one screen needs to read or change it.

## Lab Activity 2: API — discussion

**How the model, service and screen work together**

1. **Model (`models/product.dart`)** – `Product` describes the shape of one product returned by `https://dummyjson.com/products`. Its `Product.fromJson()` factory turns a raw JSON map into a typed Dart object, using `??` defaults and `num → double` conversion so a missing or differently-typed field never crashes the app. Nested JSON (dimensions, reviews, meta) gets its own small model class.
2. **Service (`services/product_service.dart`)** – `ProductService` is the only class that knows about HTTP. `getAllProducts()` builds the URL from `host` (read from `assets/.env` through `flutter_dotenv` in `constants.dart`), calls `http.get`, checks the status code, decodes the body with `jsonDecode`, and maps every item through `Product.fromJson`. It returns `Future<List<Product>>` or throws an exception. `getProductById()` does the same for one product.
3. **Screen (`screens/product_screen.dart`)** – `ProductScreen` calls the service once in `initState()` and keeps the `Future`. A `FutureBuilder` listens to that future and renders one of four states: loading spinner, error message, "No products found", or the `GridView` of product cards. The screen never touches JSON; it only works with `Product` objects.

So the data flows **API → Service (HTTP + JSON) → Model (typed object) → Screen (FutureBuilder → widgets)**.

**The new design pattern**

The project moved from a single `main.dart` to a layered folder structure:

| Folder | Responsibility |
|---|---|
| `models/` | Data classes + JSON parsing |
| `services/` | Network calls to the API |
| `providers/` | App-wide state (`ThemeProvider`) |
| `screens/` | Full pages (home, product, detail, settings) |
| `widgets/` | Reusable UI pieces (`CustomText`) |
| `constants.dart` | Shared config (API host from `.env`, colors) |

This is a separation-of-concerns (MVC/MVVM-like) pattern: each layer has one job, so the UI can change without touching the API code, the API can change by editing one service, and pieces such as `CustomText` and `DetailScreen` can be reused. `flutter_screenutil` (`.w`, `.h`, `.sp`, `.r`) keeps sizes consistent on different screen sizes, and the base URL in `.env` keeps configuration out of the code.

**Enhancements implemented**

- **Enhancement 1** – A search `TextField` above the product grid filters products by title, brand or category as you type, with a clear button.
- **Enhancement 2** – Tapping a card opens `DetailScreen` (image header + rounded content sheet like the sample) showing images, price, discount, rating, description, stock, shipping, warranty, return policy and reviews. A `Hero` animation connects the card image to the details page.
- **Enhancement 3** – A `SettingsScreen` (opened from the gear icon, route `/settings`) now holds the dark/light mode switch, backed by `ThemeProvider`.

## Lab Activity 3: API Part II — discussion

**How the cart model, service and screen interact**

1. **Model (`models/cart.dart`)** – `Cart` represents one cart from `/carts` (id, userId, totals) and holds a list of `CartProduct` items (id, title, price, quantity, discount, thumbnail). `fromJson()` converts API JSON into objects; `toJson()` converts them back, which is what we need when sending data to the API. `CartProduct.copyWith()` recalculates totals when the quantity changes.
2. **Service (`services/cart_service.dart`)** – `CartService` owns every cart request: `getAllCarts()` (`GET /carts`), `getCartById()` (`GET /carts/{id}`), `getCartByUserId()` (`GET /carts/user/{userId}`) and `addToCart()` (`POST /carts/add`). It decodes the response and returns `Cart` objects to the UI.
3. **Screen (`screens/cart_screen.dart`)** – `CartScreen` asks the service for the cart of one user and renders it with a `FutureBuilder`: loading, error, empty and list states. Each row shows the thumbnail, price, discount and quantity buttons, with subtotal/discount/total at the bottom and a *Confirm Order* button.
4. **Same detail screen** – a cart item only has a product **id**, not the full product. `DetailScreen` was written to need only a `productId`: when it receives a full `Product` (from the product grid) it shows it immediately; when it only receives an id (from the cart) it calls `ProductService.getProductById()` (`GET /products/{id}`). This is how one screen widget is reused by both the product list and the cart.

**Updated design pattern**

The layers stay the same (models → services → screens → widgets), but the app now has two feature "slices" (products and carts) that share the same building blocks. Navigation changed too: the bottom bar is now *Shop / Cart / Profile*, and Chat moved to a `FloatingActionButton` that is hidden (`floatingActionButton: null`) while the Cart page is visible, so it doesn't cover the *Confirm Order* button.

**Using get-by-id on the Cart endpoint**

- `GET /carts/{cartId}` returns **one cart object** directly, so it's parsed with `Cart.fromJson(jsonDecode(response.body))`.
- `GET /carts/user/{userId}` returns `{ "carts": [ ... ], "total": n, ... }` — a **list** of carts for that user. The service reads `data['carts']`, and since we want to show only one user's cart it returns the first one (or `null` if that user has no cart, which the screen shows as "Your cart is empty").
- `POST /carts/add` with `{ "userId": 33, "products": [ { "id": 144, "quantity": 2 } ] }` returns the new cart with full product details (title, price, thumbnail, totals). DummyJSON only *simulates* this (nothing is saved on the server), so the service keeps the returned items in memory and the cart screen merges them with the user's cart.

**Enhancements implemented**

- **Enhancement 1** – `CartScreen` renders the cart endpoint; each item is tappable and opens `DetailScreen`.
- **Enhancement 2** – Chat moved from the bottom navigation to a `FloatingActionButton` that hides on the Cart page.
- **Enhancement 3** – The cart is loaded by user id (`GET /carts/user/{id}`), and the detail page has a quantity picker + *Add to cart* button that calls `POST /carts/add`.

## Lab Activity 4: API Part III — discussion

**How the user model, service and screens interact to reach the profile**

1. **`SignInScreen`** collects the username and password, validates the form and calls `UserService.loginUser()`.
2. **`UserService.loginUser()`** sends `POST /auth/login` (`{ username, password, expiresInMins: 60 }`). On `200` it decodes the JSON (id, username, email, firstName, lastName, gender, image, accessToken, refreshToken) and calls `saveUserData()`.
3. **`saveUserData()`** turns the map into the **`User` model** (`User.fromJson`) and writes each field into **SharedPreferences**, so the data survives closing the app.
4. **`SplashScreen`** runs `_checkAuthentication()` on every launch: `UserService.isLoggedIn()` checks for a saved `accessToken`/`token`. If one exists it reads `getUserData()` and goes straight to `/home`; otherwise it goes to `/signin`. That is *persistent authentication*.
5. **`ProfileScreen`** calls `UserService.getUser()`, which reads the saved values and returns a `User` object. A `FutureBuilder` renders the avatar (`image`), full name, `@username`, email, gender and user id. *Log Out* calls `UserService.logout()` (clears SharedPreferences) and navigates to `/signin` with `pushNamedAndRemoveUntil` so the user can't go "back" into the app.

**Updated design pattern**

- **models/** now has `user.dart` next to `product.dart` and `cart.dart`.
- **services/** has `user_service.dart`, which handles both the **remote** API (`/auth/login`) and **local** storage (SharedPreferences). Screens never touch SharedPreferences directly.
- **screens/** gained `splash_screen.dart`, `signin_screen.dart` and `profile_screen.dart`.
- Routing now starts at `/` (splash) → `/signin` or `/home`, plus `/settings`.

The pattern is still Model → Service → Screen, but the service layer now also acts as a small **repository** that decides whether data comes from the network or from the device.

**Rendering the cart by the saved user id**

`CartScreen` no longer uses a hard-coded user. Before loading it calls `UserService().getUser()` and reads `user.id` (the id saved at login), then calls `CartService.getCartByUserId(user.id)` → `GET /carts/user/{id}`. The same saved id is used by `DetailScreen` when it calls `POST /carts/add`, so items are added to the logged-in user's cart. Logging in as a different DummyJSON user shows that user's cart (or "Your cart is empty" if they don't have one).

**Enhancements implemented**

- **Enhancement 1** – Custom animated splash screen (gradient, logo fade/scale, loader) that implements persistent authentication.
- **Enhancement 2** – Custom sign-in screen with form validation, show/hide password, loading state, error SnackBar and a demo-account hint.
- **Enhancement 3** – `User` model + `ProfileScreen` UI (avatar, name, username, email, gender, id, log out) and the cart rendered by the saved user id.

## Lab Activity 5: Firebase — discussion

**Setup done for this lab:** Firebase project created in the console → `npm install -g firebase-tools` + `firebase login` → `dart pub global activate flutterfire_cli` → `flutterfire configure` (generates `lib/firebase_options.dart` and `firebase.json`) → *Email/Password* sign-in method enabled in **Authentication** → `flutter pub add firebase_core firebase_auth` → `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` in `main()` before `runApp`.

**Workflow: DummyJSON vs Firebase**

| Step | DummyJSON | Firebase |
|---|---|---|
| Sign up | No real sign-up: users already exist in `https://dummyjson.com/users` (adding is only simulated) | `SignUpScreen` → `UserService.createAccount()` → `FirebaseAuth.createUserWithEmailAndPassword`. The account really exists in the Firebase console. `updateUsername()` sets the `displayName`; first/last name, age and contact no. are saved with the profile. |
| Sign in | `SignInScreen` (DummyJSON tab) → `loginUser()` → `POST /auth/login` with username + password → JSON with `accessToken` + `refreshToken` | `SignInScreen` (Firebase tab) → `signIn()` → `signInWithEmailAndPassword` → `UserCredential` with a Firebase `User` and an ID token |
| Session | `saveUserData()` writes the JSON into SharedPreferences | `saveFirebaseSession()` converts the Firebase `User` into the **same keys** (`uid`, `email`, `username`, `accessToken`…) plus `loginType = firebase` |
| Token refresh | `POST /auth/refresh` with the saved `refreshToken` | `user.getIdToken(true)`; the SDK also refreshes the ID token automatically every hour |
| Persistent login | Splash checks the saved token | Splash checks the saved token **and** `FirebaseAuth.currentUser` (the SDK keeps its own session on the device) |
| Update / delete | `PUT` / `DELETE /users/{id}` — simulated only | `updateDisplayName`, `reauthenticateWithCredential` + `updatePassword`, `delete()` — real changes |
| Log out | Clear SharedPreferences | `FirebaseAuth.signOut()` + clear SharedPreferences |

**Main idea of `UserService`**

`UserService` is the single place that knows *how* authentication works. Screens only call methods such as `loginUser`, `firebaseLogin`, `firebaseSignUp`, `getUserData`, `changeUsername`, `changePassword`, `removeAccount` and `logout`. Whatever backend is used, the session is stored with the same SharedPreferences keys and read back with `getUserData()` / `getUser()`, so the splash, profile, cart and detail screens didn't need to know about Firebase. It is shared app-wide through `ValueNotifier<UserService> userService` (the handout pattern), so every screen uses the same instance. This is the **service / repository pattern**: swap or add a backend in one file without rewriting the UI.

**Benefits of Firebase in this app**

- **Real accounts**: users can actually sign up, change their password and delete their account; DummyJSON only fakes writes.
- **Security handled for us**: passwords are hashed and stored by Google, sessions use short-lived signed ID tokens that refresh automatically, re-authentication is required for sensitive actions (`requires-recent-login`), and **Security Rules** can restrict which user may read or write which data.
- **Less backend code**: no server to build for login, password reset, email verification or token management.
- **Room to grow**: the same project adds Cloud Firestore (used for chat in Lab 6), Storage, Analytics, Crashlytics and push notifications.
- **Clear error codes** (`invalid-credential`, `email-already-in-use`, `weak-password`…) that the app turns into friendly messages with `authErrorMessage()`.

**Enhancements implemented**

- **Enhancement 1** – `UserService` has `signIn`, `createAccount`, `signOut`, `updateUsername`, `deleteAccount` and `resetPasswordFromCurrentPassword`. *Log Out* (profile and settings) calls `logout()`, which signs out of Firebase, clears the session/token and returns to `/signin`.
- **Enhancement 2** – DummyJSON and Firebase both work from the sign-in screen (toggle), with token refresh for both. New `SignUpScreen` with first name, last name, age, contact no., username, email and password (live checklist: 8+ chars, upper, lower, number, special) + confirm password.
- **Enhancement 3** – `ProfileScreen` loads data via `UserService.getUserData()`, shows different details for each login type (Firebase: age, contact no., UID; DummyJSON: gender, user id) and lets the user update the username, change the password and delete the account. Logout is also available in **Settings**.

## Lab Activity 6: Firebase Part II (Cloud Firestore chat) — discussion

**Setup:** Firestore Database created in the console (US region, production mode) with rules opened for the lab (`allow read, write: if true;`), then `flutter pub add cloud_firestore`.

**Firestore structure used when a chat starts**

```
Users (collection)
 └── {uid}                      ← one document per Firebase Auth account
       uid, email, username, firstName, lastName, age, contactNo,
       createdAt, lastLoginAt

chat_rooms (collection)
 └── {uidA_uidB}                ← the two uids SORTED and joined with "_"
       participants: [senderUid, receiverUid]
       lastMessage, lastSenderId, lastTimestamp   ← used for list previews
       └── messages (sub-collection)
             └── {autoId}
                   senderId, senderEmail, receiverId,
                   message, timestamp, seen, seenAt
```

1. **Users** – when someone signs up (or signs in for the first time after Lab 5), `UserService` writes `Users/{uid}`. The document id *and* the `uid` field are the Firebase Auth uid, which is how the chat links Firestore data back to the account. `ChatService.getUsersStream()` listens to this collection to build the chat list in real time.
2. **Starting a chat** – tapping a user opens `ChatDetailScreen` with that user's map (`tappedUser`). The current uid comes from the saved session (`userService.value.getUserData()['uid']`).
3. **Chat room id** – `ChatService.chatRoomIdFor(a, b)` puts both uids in a list, **sorts** it and joins it with `_`. Because of the sort, A→B and B→A produce the **same** id, so both people read and write the same room.
4. **Sending** – `sendMessage()` builds a `MessageModel` (senderId, senderEmail, receiverId, message, timestamp, `seen: false`) and, in one batch, adds it to `chat_rooms/{roomId}/messages` and updates the room document's `participants` / `lastMessage` / `lastTimestamp`. Writing the parent document makes the room a real document (otherwise it's only a "phantom" path that holds the sub-collection) and lets the list show a preview of the last message.
5. **Reading** – `getMessage()` streams the `messages` sub-collection ordered by `timestamp` descending into a reversed `ListView`, so new messages appear at the bottom instantly. `includeMetadataChanges: true` also delivers the moment a pending local write is confirmed by the server, which drives the *sending… → delivered* state. When the receiver opens the chat, `markAsSeen()` sets `seen: true` on the other person's messages, which turns the sender's ✓ into ✓✓ *Seen*.

**What happens if you chat yourself?**

The room id becomes `myUid_myUid` (both entries of the sorted list are the same), so Firestore creates a separate private room that only you are part of — it behaves like a "notes to self" chat. Every message has `senderId == receiverId == myUid`, so `isMe` is always true and every bubble is on the right side; there is no real "other person", so *seen* receipts mean nothing (the app skips marking them), and `participants` contains your uid twice. It doesn't break the database, but it is confusing and wastes reads/writes, which is why **Enhancement 1 removes the logged-in user from the chat list** (matched by uid and by email). If a self-chat is opened anyway, the detail screen shows a banner explaining that it is a private room.

**Enhancements implemented**

- **Enhancement 1 – User display**: the chat list shows every document in `Users` except the logged-in user, with an avatar initial, full name, last-message preview ("You: …") and time, sorted by most recent conversation.
- **Enhancement 2 – Search**: a search bar at the top filters users live by first name, last name, full name, username or email, with a clear button and a "No users match" state.
- **Enhancement 3 – Chat detail redesign**: avatar + name + email header; navy-gradient bubbles on the right for the sender and neutral bubbles on the left for the receiver, with a corner "tail" on the speaking side; date separators (Today / Yesterday / date); per-message time; sending states (🕓 sending… → ✓ delivered → gold ✓✓ seen, plus a *Sending… / Delivered / Seen* label under your latest message); fade + slide-in animation for new messages (from the right for sent, from the left for received) and animated status icons; rounded pill composer whose send button scales and turns gold when there is text.
- The home screen **FloatingActionButton** now opens this Chat List UI (still hidden on the Cart page). Chat requires a Firebase account; DummyJSON users see a notice instead.
