#pragma once
#include "HwAircraft.h"
#include <string>
#include <vector>

namespace hw
{
struct Vec3 { double x = 0, y = 0, z = 0; };
enum class MeshMaterial { Paint, Accent, Dark, Metal, Glass, Tire, PropDisc, Interior };
enum class MeshAnim { None, AileronL, AileronR, Elevator, Rudder, FlapL, FlapR, SpoilerL, SpoilerR, Propeller, PropDisc, Gear, GearSteer };

/** Ein starres Bauteil. Unreal-Achsen: x vorne, y rechts, z oben, Meter, Ursprung im Schwerpunkt. */
struct MeshPart
{
	std::string name;
	MeshMaterial material = MeshMaterial::Paint;
	MeshAnim anim = MeshAnim::None;
	Vec3 pivot;        // Drehpunkt; Vertices sind relativ dazu
	Vec3 axis{0, 1, 0};
	std::vector<Vec3> vertices, normals;
	std::vector<int> indices; // Dreiecke in Unreal-Drehsinn (cross(b-a,c-a) zeigt gegen die Normale)
};
HIMMELSWEITCORE_API std::vector<MeshPart> BuildAircraftMesh(const AircraftSpec& a);
} // namespace hw
