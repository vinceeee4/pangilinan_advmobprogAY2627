Lab Activity 2: API

For this lab, we separated the app into layers (models/, services/, providers/, screens/, and widgets/) so the UI doesn't handle raw JSON or HTTP requests directly. ProductService fetches the data from the DummyJSON API and converts it into Product objects using fromJson(), which ProductScreen then displays using a FutureBuilder. We also added live search filtering, a DetailScreen with a Hero animation, and a SettingsScreen for the theme toggle.
