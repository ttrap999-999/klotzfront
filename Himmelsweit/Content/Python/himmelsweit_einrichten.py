"""Legt die Materialien und Blueprints von Himmelsweit an (/Game/Himmelsweit).

Laeuft beim ersten Oeffnen des Projekts von selbst (init_unreal.py). Vorhandene Dateien bleiben unberuehrt.
Klappt etwas nicht, benutzt das Spiel Ersatzmaterialien der Engine; der Grund steht im Ausgabeprotokoll.
"""
import os

import unreal

MAT = "/Game/Himmelsweit/Materialien"
TEX = "/Game/Himmelsweit/Texturen"
BP = "/Game/Himmelsweit/Blueprints"
mel = unreal.MaterialEditingLibrary
eal = unreal.EditorAssetLibrary
P = unreal.MaterialProperty

# Fehlt eine davon, ist die Einrichtung noch nicht vollstaendig
DATEIEN = [MAT + "/M_HimBasis", MAT + "/M_HimGlas", MAT + "/M_HimAnzeige", MAT + "/M_HimWolken", BP + "/BP_HimFlugzeug"]


def fertig():
    return all(eal.does_asset_exist(d) for d in DATEIEN)


def werkzeuge():
    return unreal.AssetToolsHelpers.get_asset_tools()


def neues_material(name, **eigenschaften):
    m = werkzeuge().create_asset(name, MAT, unreal.Material, unreal.MaterialFactoryNew())
    if m is None:
        raise RuntimeError("Material %s konnte nicht angelegt werden" % name)
    for k, v in eigenschaften.items():
        m.set_editor_property(k, v)
    return m


def knoten(m, art, x=-600, y=0, **eigenschaften):
    k = mel.create_material_expression(m, art, x, y)
    if k is None:
        raise RuntimeError("Materialknoten %s fehlt in dieser Unreal-Version" % art)
    for n, v in eigenschaften.items():
        k.set_editor_property(n, v)
    return k


def zahl(m, name, wert, y):
    return knoten(m, unreal.MaterialExpressionScalarParameter, -900, y, parameter_name=name, default_value=wert)


def farbe(m, name, wert, y):
    return knoten(m, unreal.MaterialExpressionVectorParameter, -900, y, parameter_name=name, default_value=unreal.LinearColor(*wert))


def verbinde(von, nach, eingaenge, ausgang=""):
    """Verbindet mit dem ersten passenden Eingangsnamen (die Namen wechseln zwischen Versionen)."""
    for e in eingaenge:
        if mel.connect_material_expressions(von, ausgang, nach, e):
            return
    raise RuntimeError("Eingang %s nicht gefunden an %s" % (eingaenge, nach.get_name()))


def ausgabe(von, eigenschaft, ausgang=""):
    if not mel.connect_material_property(von, ausgang, eigenschaft):
        raise RuntimeError("Materialausgang %s laesst sich nicht verbinden" % eigenschaft)


def belichtungsfest(m, von, y=500):
    """Gleicht die automatische Belichtung aus: Anzeigen und Lampen sind bei Tag und Nacht gleich gut lesbar."""
    b = knoten(m, unreal.MaterialExpressionEyeAdaptationInverse, -250, y)
    verbinde(von, b, ["LightValue", "Light Value", "LightValueInput", ""])
    return b


def speichern(m):
    mel.recompile_material(m)
    eal.save_loaded_asset(m)


def basis():
    m = neues_material("M_HimBasis", used_with_instanced_static_meshes=True)
    f = farbe(m, "Color", (0.5, 0.5, 0.5, 1), 0)
    ausgabe(f, P.MP_BASE_COLOR)
    ausgabe(zahl(m, "Rauheit", 0.6, 200), P.MP_ROUGHNESS)
    ausgabe(zahl(m, "Metall", 0.0, 300), P.MP_METALLIC)
    mal = knoten(m, unreal.MaterialExpressionMultiply, -500, 450)
    verbinde(f, mal, ["A"])
    verbinde(zahl(m, "Leuchten", 0.0, 500), mal, ["B"])
    ausgabe(belichtungsfest(m, mal), P.MP_EMISSIVE_COLOR)
    speichern(m)


def glas():
    m = neues_material("M_HimGlas", used_with_instanced_static_meshes=True, blend_mode=unreal.BlendMode.BLEND_TRANSLUCENT)
    ausgabe(farbe(m, "Color", (0.1, 0.16, 0.2, 1), 0), P.MP_BASE_COLOR)
    ausgabe(zahl(m, "Deckkraft", 0.35, 200), P.MP_OPACITY)
    ausgabe(knoten(m, unreal.MaterialExpressionConstant, -600, 320, r=0.1), P.MP_ROUGHNESS)
    speichern(m)


def anzeige():
    m = neues_material("M_HimAnzeige", shading_model=unreal.MaterialShadingModel.MSM_UNLIT)
    t = knoten(m, unreal.MaterialExpressionTextureSampleParameter2D, -900, 0, parameter_name="SlateUI")
    ausgabe(belichtungsfest(m, t, 0), P.MP_EMISSIVE_COLOR)
    speichern(m)


WOLKEN_HLSL = """
float2 p = WP.xy + Versatz.xy;
float verteilung = Texture2DSampleLevel(Tex, TexSampler, p / 9.6e6, 0).b;
float gross = Texture2DSampleLevel(Tex, TexSampler, p / 1.2e6, 0).r;
float h = saturate(Hoehe);
float form = gross * 0.65 + verteilung * 0.35;
float dicht = saturate((form - (1.0 - Bedeckung * 1.05)) / 0.18);
// unten flach, oben rund; dichtere Stellen wachsen hoeher
dicht *= saturate(h * 8.0) * saturate((1.0 - h) / (0.25 + 0.75 * dicht));
if (dicht <= 0.001) return 0.0;
float fein = Texture2DSampleLevel(Tex, TexSampler, (p + WP.z * float2(0.35, 0.21)) / 1.5e5, 0).g;
dicht = saturate(dicht - (1.0 - fein) * 0.4 * (1.0 - dicht));
return dicht * lerp(0.008, 0.05, saturate(Dichte));
"""


def wolken():
    textur = TEX + "/T_HimWolken"
    if not eal.does_asset_exist(textur):
        a = unreal.AssetImportTask()
        a.filename = os.path.join(unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir()), "Werkzeuge", "Quellen", "wolken_rauschen.png")
        a.destination_path, a.destination_name = TEX, "T_HimWolken"
        a.automated, a.save = True, True
        werkzeuge().import_asset_tasks([a])
    t = eal.load_asset(textur)
    if t is None:
        raise RuntimeError("Wolkentextur fehlt")
    t.set_editor_property("srgb", False)
    t.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_VECTOR_DISPLACEMENTMAP)
    eal.save_loaded_asset(t)

    m = neues_material("M_HimWolken", material_domain=unreal.MaterialDomain.MD_VOLUME, blend_mode=unreal.BlendMode.BLEND_ADDITIVE, used_with_volumetric_cloud=True)
    c = knoten(m, unreal.MaterialExpressionCustom, -350, 200, code=WOLKEN_HLSL, output_type=unreal.CustomMaterialOutputType.CMOT_FLOAT1)
    eingaenge = []
    for n in ("WP", "Tex", "Versatz", "Hoehe", "Bedeckung", "Dichte"):
        e = unreal.CustomInput()
        e.set_editor_property("input_name", n)
        eingaenge.append(e)
    c.set_editor_property("inputs", eingaenge)
    ort = knoten(m, unreal.MaterialExpressionWorldPosition, -900, 0)
    if hasattr(unreal, "MaterialExpressionTruncateLWC"):
        kurz = knoten(m, unreal.MaterialExpressionTruncateLWC, -700, 0)
        verbinde(ort, kurz, [""])
        ort = kurz
    verbinde(ort, c, ["WP"])
    verbinde(knoten(m, unreal.MaterialExpressionTextureObjectParameter, -900, 150, parameter_name="Rauschen", texture=t,
                    sampler_type=unreal.MaterialSamplerType.SAMPLERTYPE_LINEAR_COLOR), c, ["Tex"])
    verbinde(farbe(m, "Versatz", (0, 0, 0, 0), 300), c, ["Versatz"])
    probe = knoten(m, unreal.MaterialExpressionCloudSampleAttribute, -900, 450)
    for name in ("NormAltitudeInLayer", "NormalizedAltitudeInLayer", "Norm Altitude In Layer"):
        if mel.connect_material_expressions(probe, name, c, "Hoehe"):
            break
    else:
        raise RuntimeError("Wolkenhoehe nicht gefunden")
    verbinde(zahl(m, "Bedeckung", 0.4, 600), c, ["Bedeckung"])
    verbinde(zahl(m, "Dichte", 0.5, 700), c, ["Dichte"])
    ausgabe(knoten(m, unreal.MaterialExpressionConstant3Vector, -350, 0, constant=unreal.LinearColor(0.97, 0.98, 1, 1)), P.MP_BASE_COLOR)
    ausgabe(c, P.MP_SUBSURFACE_COLOR)  # heisst in Volumen-Materialien "Extinction"
    speichern(m)


def blueprint(name, klasse):
    f = unreal.BlueprintFactory()
    f.set_editor_property("parent_class", klasse)
    b = werkzeuge().create_asset(name, BP, unreal.Blueprint, f)
    if b is None:
        raise RuntimeError("Blueprint %s konnte nicht angelegt werden" % name)
    unreal.BlueprintEditorLibrary.compile_blueprint(b)
    eal.save_loaded_asset(b)


def einrichten():
    schritte = [
        (MAT + "/M_HimBasis", basis),
        (MAT + "/M_HimGlas", glas),
        (MAT + "/M_HimAnzeige", anzeige),
        (MAT + "/M_HimWolken", wolken),
        (BP + "/BP_HimFlugzeug", lambda: blueprint("BP_HimFlugzeug", unreal.HimFlugzeug)),
    ]
    fehler = 0
    for pfad, tu in schritte:
        if eal.does_asset_exist(pfad):
            continue
        try:
            tu()
            unreal.log("Himmelsweit: %s angelegt" % pfad)
        except Exception as e:  # ein fehlendes Material darf den Rest nicht aufhalten
            fehler += 1
            unreal.log_error("Himmelsweit: %s: %s" % (pfad, e))
            if eal.does_asset_exist(pfad):
                eal.delete_asset(pfad)  # halbfertiges Material, eben von diesem Skript angelegt
    if fehler:
        unreal.log_warning("Himmelsweit: %d Teile fehlen. Das Spiel laeuft mit Ersatzmaterialien weiter." % fehler)
    else:
        unreal.log("Himmelsweit: Einrichtung vollstaendig.")
    return fehler


if __name__ == "__main__":
    einrichten()
