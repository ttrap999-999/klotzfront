#pragma once
#include <cmath>
#include <cstdio>
#include <fstream>
#include <sstream>
#include <string>
static int g_fehler = 0, g_anzahl = 0;
inline void Pruefe(bool ok, const char* text, double wert = NAN)
{
	++g_anzahl;
	if (!ok) ++g_fehler;
	if (std::isnan(wert)) std::printf("%s  %s\n", ok ? "  ok  " : "FEHLER", text);
	else std::printf("%s  %s  [%.3f]\n", ok ? "  ok  " : "FEHLER", text, wert);
}
inline std::string Datei(const std::string& p)
{
	std::ifstream f(p, std::ios::binary);
	std::stringstream s;
	s << f.rdbuf();
	return s.str();
}
inline int Ergebnis()
{
	std::printf("\n%d Pruefungen, %d Fehler\n", g_anzahl, g_fehler);
	return g_fehler ? 1 : 0;
}
