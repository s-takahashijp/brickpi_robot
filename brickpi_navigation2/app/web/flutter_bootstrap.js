{{flutter_js}}
{{flutter_build_config}}
_flutter.loader.load({
  config: {
    // The app must work on a home LAN without internet. Characters that the bundled font does
    // not contain (emoji, for example) would otherwise make the engine download fallback fonts
    // from https://fonts.gstatic.com/s/. Point it at our own server instead: such characters are
    // then simply not drawn unless matching font files are placed in web/fallback_fonts/.
    fontFallbackBaseUrl: 'fallback_fonts/',
  },
});
