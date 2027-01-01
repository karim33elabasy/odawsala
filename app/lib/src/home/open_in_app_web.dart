import 'dart:js_interop';

@JS('window.location.assign')
external void _assign(String url);

/// Sends the browser to an `odawsala://` link, which the installed app answers.
/// Nothing happens where the app is not installed.
void openInApp(Uri link) => _assign(link.toString());
