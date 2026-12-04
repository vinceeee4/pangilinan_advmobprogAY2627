Lab Activity 1: Ephemeral vs. App State — discussion
In this activity, I learned the difference between local UI state and shared app state. The counter uses setState() because only CounterScreen needs that value, while the dark/light theme uses Provider (ThemeModel) so toggling the switch updates the whole app at once. Basically, I should stick to setState() for single-widget values and move data into a ChangeNotifier once multiple screens need access to it.

Lab Activity 2: API — discussion
For this lab, we separated the app into layers (models/, services/, providers/, screens/, and widgets/) so the UI doesn't handle raw JSON or HTTP requests directly. ProductService fetches the data from the DummyJSON API and converts it into Product objects using fromJson(), which ProductScreen then displays using a FutureBuilder. We also added live search filtering, a DetailScreen with a Hero animation, and a SettingsScreen for the theme toggle.
