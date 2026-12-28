using UnrealBuildTool;

public class HimmelsweitTarget : TargetRules
{
	public HimmelsweitTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Game;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.AddRange(new string[] { "HimmelsweitCore", "Himmelsweit" });
	}
}
