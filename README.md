Lab Activity 1: Ephemeral vs. App State - discussion

In this activity, I learned the difference between local UI state and shared app state. The counter uses setState() because only CounterScreen needs that value, while the dark/light theme uses Provider (ThemeModel) so toggling the switch updates the whole app at once. Basically, I should stick to setState() for single-widget values and move data into a ChangeNotifier once multiple screens need access to it.
