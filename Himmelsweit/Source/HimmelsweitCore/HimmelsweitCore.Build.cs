using System.IO;
using UnrealBuildTool;

// Engine-freier Kern: Flugphysik (JSBSim), Regler, Daten, Spielregeln. Nutzt die normale C++-Bibliothek.
public class HimmelsweitCore : ModuleRules
{
	public HimmelsweitCore(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.NoPCHs;
		bUseUnity = false;
		bEnableExceptions = true; // JSBSim meldet Fehler als Ausnahmen; sie werden in HwFlightModel.cpp abgefangen
		bUseRTTI = true;
		PublicDependencyModuleNames.Add("Core");

		// Wird von Werkzeuge/Einrichten.ps1 angelegt
		string Jsb = Path.GetFullPath(Path.Combine(ModuleDirectory, "..", "..", "ThirdParty", "JSBSim"));
		string Lib = Path.Combine(Jsb, "lib", Target.Platform == UnrealTargetPlatform.Win64 ? "JSBSim.lib" : "libJSBSim.a");
		if (!File.Exists(Lib))
		{
			throw new BuildException("JSBSim fehlt (" + Lib + "). Bitte zuerst Werkzeuge/Einrichten.ps1 ausfuehren.");
		}
		PublicSystemIncludePaths.Add(Path.Combine(Jsb, "include"));
		PublicAdditionalLibraries.Add(Lib);
		PrivateDefinitions.Add("JSBSIM_STATIC_LINK=1");
		PrivateDefinitions.Add("_USE_MATH_DEFINES=1");
		PrivateDefinitions.Add("JSBSIM_VERSION=\"1.3.3\"");
		if (Target.Platform == UnrealTargetPlatform.Win64)
		{
			PublicSystemLibraries.AddRange(new string[] { "ws2_32.lib", "wsock32.lib" });
		}
	}
}
