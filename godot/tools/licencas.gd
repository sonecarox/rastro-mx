extends SceneTree
## Extrai os avisos oficiais da própria versão de Godot usada pelo projeto.
func _initialize() -> void:
	var license := FileAccess.open("res://licenses/Godot-MIT.txt",FileAccess.WRITE)
	license.store_string(Engine.get_license_text())
	license.close()
	var statements := FileAccess.open("res://licenses/Godot-Third-Party.txt",FileAccess.WRITE)
	statements.store_line("Godot Engine " + Engine.get_version_info().string)
	statements.store_line("https://godotengine.org/license/\n")
	for component in Engine.get_copyright_info():
		statements.store_line(component.name)
		for part in component.parts:
			statements.store_line("  Files  " + ", ".join(part.files))
			for owner in part.copyright:
				statements.store_line("  Copyright " + owner)
			statements.store_line("  License  " + part.license)
		statements.store_line("")
	var licenses := Engine.get_license_info()
	for license_id: String in licenses:
		statements.store_line("\n"+license_id+"\n")
		statements.store_line(licenses[license_id])
	statements.close()
	print(Engine.get_copyright_info().size()," componentes, ",licenses.size()," licenças")
	quit()