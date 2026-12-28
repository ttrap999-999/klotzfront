"""Wird vom Unreal-Editor beim Start ausgefuehrt: richtet das Projekt beim ersten Mal ein."""
import unreal

_griff = None


def _warten(_dt):
    global _griff
    if unreal.AssetRegistryHelpers.get_asset_registry().is_loading_assets():
        return
    unreal.unregister_slate_post_tick_callback(_griff)
    import himmelsweit_einrichten as h

    if not h.fertig():
        h.einrichten()


_griff = unreal.register_slate_post_tick_callback(_warten)
