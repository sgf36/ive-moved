from deep_translator import MyMemoryTranslator

t = MyMemoryTranslator(source="en-GB", target="it-IT")
print(t.translate("Update your password manager"))
print(t.translate("Passwords are never stored in I've Moved."))
