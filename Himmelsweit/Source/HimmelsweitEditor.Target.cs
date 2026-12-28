using UnrealBuildTool;

public class HimmelsweitEditorTarget : TargetRules
{
	public HimmelsweitEditorTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Editor;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.AddRange(new string[] { "HimmelsweitCore", "Himmelsweit" });
	}
}
