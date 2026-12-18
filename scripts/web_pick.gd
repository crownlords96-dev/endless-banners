## The web build's stand-in for FileDialog (EditIO.file_dialog): same fields and
## signal, but popup_centered opens the browser's own file picker (on the iPad:
## Photos, Files, camera). The picked file is copied to user://picked/ and its
## path is sent with file_selected, so the editors' code stays the same.
extends Node

signal file_selected(path: String)

var file_mode := 0
var access := 0
var filters := PackedStringArray()
var use_native_dialog := true
var title := ""
var _cb: JavaScriptObject


func popup_centered(_size := Vector2i.ZERO) -> void:
	var accept := []
	var images := false
	for f in filters:
		for part in String(f).split(";")[0].split(","):
			var e := part.strip_edges().trim_prefix("*")
			if e.begins_with("."):
				accept.append(e)
				if e in [".png", ".jpg", ".jpeg", ".webp"]:
					images = true
	if images:
		accept.append("image/*")
	_cb = JavaScriptBridge.create_callback(_picked)
	var win = JavaScriptBridge.get_interface("window")
	if not bool(JavaScriptBridge.eval("typeof window.godotPick === 'function'", true)):
		JavaScriptBridge.eval("""
window.godotPick = function (accept, cb) {
  var i = document.createElement('input');
  i.type = 'file';
  i.accept = accept;
  i.style.display = 'none';
  document.body.appendChild(i);
  i.onchange = function () {
    var f = i.files[0];
    document.body.removeChild(i);
    if (!f) return;
    var r = new FileReader();
    r.onload = function () {
      var b = new Uint8Array(r.result), s = '';
      for (var k = 0; k < b.length; k += 32768) s += String.fromCharCode.apply(null, b.subarray(k, k + 32768));
      cb(f.name, btoa(s));
    };
    r.readAsArrayBuffer(f);
  };
  i.click();
};""", true)
	win.godotPick(",".join(accept), _cb)


func _picked(args: Array) -> void:
	var name := String(args[0]).validate_filename()
	DirAccess.make_dir_recursive_absolute("user://picked")
	var p := "user://picked/" + name
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer(Marshalls.base64_to_raw(String(args[1])))
	f.close()
	file_selected.emit(ProjectSettings.globalize_path(p))
