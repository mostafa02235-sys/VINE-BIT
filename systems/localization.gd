class_name Localization
## English and Arabic. English text is the key, so a missing entry simply shows English.
## Labels and buttons translate themselves; text with numbers goes through f().

const LANGUAGES := {"en": "English", "ar": "العربية"}


## "" in the settings means: follow the phone.
static func current(choice: String) -> String:
	if LANGUAGES.has(choice):
		return choice
	return "ar" if OS.get_locale_language() == "ar" else "en"


static func install() -> void:
	var t := Translation.new()
	t.locale = "ar"
	for k: String in ArabicStrings.TABLE:
		t.add_message(k, ArabicStrings.TABLE[k])
	TranslationServer.add_translation(t)


static func apply(choice: String) -> void:
	var lang := current(choice)
	TranslationServer.set_locale(lang)
	var root := (Engine.get_main_loop() as SceneTree).root
	root.set_layout_direction(Window.LAYOUT_DIRECTION_RTL if lang == "ar" else Window.LAYOUT_DIRECTION_LTR)


static func is_rtl() -> bool:
	return TranslationServer.get_locale().begins_with("ar")


static func t(text: String) -> String:
	return TranslationServer.translate(text)


## Translates the pattern, then fills in the values.
static func f(pattern: String, values: Variant) -> String:
	return String(TranslationServer.translate(pattern)) % values
