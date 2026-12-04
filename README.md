Lab Activity 1: Ephemeral vs. App State — discussion
In this activity, I learned the difference between local UI state and shared app state. The counter uses setState() because only CounterScreen needs that value, while the dark/light theme uses Provider (ThemeModel) so toggling the switch updates the whole app at once. Basically, I should stick to setState() for single-widget values and move data into a ChangeNotifier once multiple screens need access to it.

Lab Activity 2: API — discussion
For this lab, we separated the app into layers (models/, services/, providers/, screens/, and widgets/) so the UI doesn't handle raw JSON or HTTP requests directly. ProductService fetches the data from the DummyJSON API and converts it into Product objects using fromJson(), which ProductScreen then displays using a FutureBuilder. We also added live search filtering, a DetailScreen with a Hero animation, and a SettingsScreen for the theme toggle.

Lab Activity 3: API Part II — discussion
This lab follows the same layered structure for the cart feature using Cart and CartProduct models alongside CartService to handle GET /carts/user/{userId} and POST /carts/add. Since DummyJSON only simulates adding items, CartService keeps added products in memory so CartScreen can merge and display them, while tapping any item reuses DetailScreen by fetching the full product via its ID. We also moved Chat to a FloatingActionButton that hides on the Cart tab so it doesn't block the Confirm Order button.

Lab Activity 4: API Part III — discussion
Here, UserService handles both the /auth/login POST request and local storage via SharedPreferences so user details and tokens stay saved after closing the app. On startup, SplashScreen checks for a saved token to decide whether to route straight to /home or back to /signin, while ProfileScreen loads the stored User data and clears it on logout. Instead of using a hardcoded user ID, CartScreen and DetailScreen now read the logged-in user's saved ID to load and update their specific cart.

Lab Activity 5: Firebase — discussion
In this lab, we integrated Firebase Authentication alongside DummyJSON inside UserService, keeping the same SharedPreferences session keys so the splash, profile, and cart screens work with either login method without needing UI rewrites. Unlike DummyJSON, which only simulates changes, Firebase lets users actually create accounts on SignUpScreen, update their username or password, and delete their account. We also updated ProfileScreen to display login-specific details and added a logout option inside Settings.
