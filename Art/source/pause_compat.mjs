// Keep the art overlays compatible with pausing and replacing the active scene.
export function pauseCompatible(file, text) {
 if (file==='scripts/view/hud.gd') {
  return text.replace('func _layout() -> void:\n','func _layout() -> void:\n\tif not is_inside_tree(): return\n')
   .replace(/\t\tvar key := (_label\(str\(i \+ 1\)[^\n]+)\n\t\tif sk\["cost"\] == 0: cost.add_child\(key\)/,
    '\t\tif sk["cost"] == 0:\n\t\t\tcost.add_child($1)')
 }
 if (file==='scripts/view/show.gd') {
  text=text.replace('extends RefCounted','extends Node').replace('func _init(main)','func _init(main = null)')
   .replace('while spinning and is_instance_valid(orbit):','while spinning and is_instance_valid(orbit):\n\t\t\tif m.get_tree().paused:\n\t\t\t\tawait m.get_tree().process_frame\n\t\t\t\tcontinue')
 }
 if (['scripts/view/show.gd','scripts/view/unit_view.gd'].includes(file)) {
  return text.replace(/create_timer\(([\d.]+|dur)\)/g,'create_timer($1, false)').replaceAll('true, false, true).timeout','false, false, true).timeout')
 }
 return text
}
