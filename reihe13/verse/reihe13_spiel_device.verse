# REIHE 13 - komplette Spielsteuerung.
# Dieses Geraet genau EINMAL auf X 0 / Y 0 / Z 0 stellen, Drehung 0. Alle Orte werden von hier aus berechnet.
using { /Fortnite.com/Characters }
using { /Fortnite.com/Devices }
using { /Fortnite.com/Game }
using { /Fortnite.com/Playspaces }
using { /UnrealEngine.com/Temporary/Diagnostics }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Verse.org/Random }
using { /Verse.org/Simulation }

kapitel := enum{Flugzeug, Wald, Huette, Stollen, Kammern, Halle, Schacht, Hoehle, Flucht, Ende}

# Meldet, welcher Knopf gedrueckt wurde.
knopf_lauscher := class:
    Spiel:reihe13_spiel_device
    Nummer:int

    BeiDruck(Agent:agent):void =
        Spiel.KnopfGedrueckt(Agent, Nummer)

reihe13_spiel_device := class(creative_device):

    # --- Knoepfe (Reihenfolge: siehe Anleitung) ----------------------------
    # 0 Jacke, 1 Bordkarte, 2 Hase, 3-5 Sicherungen, 6 Passagierliste, 7 Sicherungskasten, 8 Loslassen, 9 Mitnehmen
    # 10-11 Kanister, 12 Generator, 13 Funk, 14-16 Tagebuch, 17 Schluessel, 18 Zeichnung, 19 Telefon, 20 Kassette
    # 21 Dienstbuch, 22-24 Raeder, 25 Akte, 26-28 Ventile, 29 Aufzug, 30 Mias Koffer, 31 Handy, 32 Flugschreiber
    # 33 Namen rufen, 34 Gitter aufschliessen, 35-37 Tresor, 38-41 Bauklotz Rot/Gelb/Blau/Gruen
    # 42-44 Flughafen-Computer, 45 Klingel, 46-48 Archiv-Computer, 49-59 Zettel und Laptops
    @editable
    Knoepfe:[]button_device = array{}

    # --- Figuren und Dinge (umgewandelte Props) -----------------------------
    @editable
    WesenSteht:creative_prop = creative_prop{}
    @editable
    WesenGreift:creative_prop = creative_prop{}
    @editable
    MiaSitzt:creative_prop = creative_prop{}
    @editable
    MiaStarrt:creative_prop = creative_prop{}
    @editable
    MiaSteht:creative_prop = creative_prop{}
    @editable
    Hase:creative_prop = creative_prop{}
    @editable
    HallenTor:creative_prop = creative_prop{}
    @editable
    Gitter:creative_prop = creative_prop{}
    @editable
    Stahltuer:creative_prop = creative_prop{}
    @editable
    Zimmertuer:creative_prop = creative_prop{}

    # --- Kameras und Gegenstaende -------------------------------------------
    @editable
    FlugKamera:gameplay_camera_fixed_point_device = gameplay_camera_fixed_point_device{}
    @editable
    Taschenlampe:item_granter_device = item_granter_device{}
    @editable
    RundenEnde:end_game_device = end_game_device{}

    # --- Licht ----------------------------------------------------------------
    @editable
    LichtFlugzeug:[]customizable_light_device = array{}
    @editable
    LichtFeuerFenster:[]customizable_light_device = array{}
    @editable
    LichtStollen:[]customizable_light_device = array{}
    @editable
    LichtHalle:[]customizable_light_device = array{}
    @editable
    LichtHuette:[]customizable_light_device = array{}
    # Reihenfolge: vom Eingang zum Ende des Gangs
    @editable
    LichtKammern:[]customizable_light_device = array{}
    @editable
    LichtSchacht:[]customizable_light_device = array{}
    @editable
    LichtHoehle:[]customizable_light_device = array{}

    # --- Toene ------------------------------------------------------------------
    # Schreie: beliebig viele, es kommt nie zweimal hintereinander derselbe
    @editable
    TonSchreie:[]audio_player_device = array{}
    @editable
    TonFluestern:audio_player_device = audio_player_device{}
    @editable
    TonHerz:audio_player_device = audio_player_device{}
    @editable
    TonKnarren:audio_player_device = audio_player_device{}
    @editable
    TonMotor:audio_player_device = audio_player_device{}
    @editable
    TonAbsturz:audio_player_device = audio_player_device{}
    @editable
    TonGong:audio_player_device = audio_player_device{}
    @editable
    TonFund:audio_player_device = audio_player_device{}
    @editable
    TonFunk:audio_player_device = audio_player_device{}
    @editable
    TonKlopfen:audio_player_device = audio_player_device{}
    @editable
    TonMetall:audio_player_device = audio_player_device{}
    @editable
    TonPfeife:audio_player_device = audio_player_device{}

    # --- Zahlen zum Einstellen ---------------------------------------------------
    @editable
    SchreckPauseKurz:float = 45.0
    @editable
    SchreckPauseLang:float = 85.0
    @editable
    WesenTempo:float = 230.0
    @editable
    FangAbstand:float = 170.0
    @editable
    FluchtTempo:float = 390.0
    # Testmodus: kurze Texte, Schrecken alle 10 Sekunden
    @editable
    Testmodus:logic = false

    var HudVon:[player]reihe13_hud = map{}
    var Stand:kapitel = kapitel.Flugzeug
    var Spuren:int = 0
    var SpurGefunden:[]logic = array{false, false, false, false, false}
    var Sicherungen:int = 0
    var SicherungWeg:[]logic = array{false, false, false}
    var ListeGelesen:logic = false
    var TorOffen:logic = false
    var Wahl:int = 0
    var LetzterSchrei:int = -1
    var LetzterSchreck:int = -1
    var SchreckLaeuft:logic = false
    var Gefangen:int = 0
    var Redet:logic = false
    var Kanister:int = 0
    var GeneratorAn:logic = false
    var FunkBenutzt:logic = false
    var HatSchluessel:logic = false
    var GitterOffen:logic = false
    var ImHaus:logic = false
    var Seiten:int = 0
    var Ziffern:[]int = array{1, 1, 3}
    var RadWerte:[]int = array{0, 0, 0}
    var ZiffernGefunden:int = 0
    var CodeRichtig:logic = false
    var KofferOffen:logic = false
    var Ventile:int = 0
    var AufzugAn:logic = false
    var TresorWerte:[]int = array{0, 0, 0}
    var TresorOffen:logic = false
    var KlotzSchritt:int = 0
    var ZimmerGeloest:logic = false
    var Klingeln:int = 0
    var FluchtNr:int = 0
    var Geschafft:logic = false

    # Meter im Ort -> Punkt in der Welt. Die acht Orte liegen je 100 m auseinander.
    Ort(Nummer:int, X:float, Y:float, Z:float):vector3 =
        GetTransform().Translation + vector3{X := X * 100.0, Y := (Y + Nummer * 100.0) * -100.0, Z := Z * 100.0}

    # Grad gegen den Uhrzeigersinn wie im Bauplan. 0 = Blick nach +X.
    Drehung(Grad:float):rotation =
        MakeRotationFromYawPitchRollDegrees(-Grad, 0.0, 0.0)

    Versteck():vector3 = Ort(0, 0.0, -30.0, -30.0)

    OnBegin<override>()<suspends>:void =
        for (Nummer -> Knopf : Knoepfe):
            Lauscher:knopf_lauscher = knopf_lauscher{Spiel := Self, Nummer := Nummer}
            Knopf.InteractedWithEvent.Subscribe(Lauscher.BeiDruck)
            Knopf.Disable()
        if (Knoepfe.Length <> 60):
            Print("REIHE 13: Knoepfe braucht genau 60 Eintraege, gefunden: {Knoepfe.Length}")
        # Der Code der Stahltuer ist in jeder Runde ein anderer
        set Ziffern = array{GetRandomInt(1, 9), GetRandomInt(1, 9), GetRandomInt(1, 9)}
        KnopfTexte()
        AllesVerstecken()
        for (Spieler : GetPlayspace().GetPlayers()):
            Anmelden(Spieler)
        GetPlayspace().PlayerAddedEvent().Subscribe(SpaeterSpieler)
        GetPlayspace().PlayerRemovedEvent().Subscribe(SpielerWeg)
        Sleep(1.0)
        KapitelFlugzeug()
        spawn{SchreckRegie()}
        spawn{GrenzWache()}
        KapitelWald()
        KapitelHuette()
        KapitelGitter()
        KapitelStollen()
        KapitelKammern()
        KapitelHalle()
        KapitelSchacht()
        KapitelHoehle()

    KnopfTexte():void =
        Texte:[]string = array:
            "Gelber Stofffetzen"
            "Bordkarte 13A"
            "Herr Löffel"
            "Sicherung nehmen"
            "Sicherung nehmen"
            "Sicherung nehmen"
            "Passagierliste lesen"
            "Sicherungen einsetzen"
            "Hasen zurückgeben und loslassen"
            "Mia mit nach Hause nehmen"
            "Benzinkanister nehmen"
            "Benzinkanister nehmen"
            "Generator starten"
            "Funkgerät benutzen"
            "Tagebuch lesen"
            "Tagebuch lesen"
            "Tagebuch lesen"
            "Schlüssel nehmen"
            "Zeichnung ansehen"
            "Telefon abheben"
            "Kassette abspielen"
            "Dienstbuch lesen"
            "Rad 1 drehen: 0"
            "Rad 2 drehen: 0"
            "Rad 3 drehen: 0"
            "Akte lesen"
            "Ventil aufdrehen"
            "Ventil aufdrehen"
            "Ventil aufdrehen"
            "Aufzug rufen"
            "Mias Koffer öffnen"
            "Handy aufheben"
            "Flugschreiber abspielen"
            "Den Namen rufen"
            "Gitter aufschließen"
            "Tresor, Ziffer 1: 0"
            "Tresor, Ziffer 2: 0"
            "Tresor, Ziffer 3: 0"
            "Roter Bauklotz"
            "Gelber Bauklotz"
            "Blauer Bauklotz"
            "Grüner Bauklotz"
            "Eingabe: Sitz 13A"
            "Eingabe: Sitz 13B"
            "Eingabe: Sitz 12C"
            "Klingel drücken"
            "Eingabe: 1913"
            "Eingabe: 1931"
            "Eingabe: 1954"
            "Zettel lesen"
            "Zettel lesen"
            "Laptop benutzen"
            "Zettel lesen"
            "Zettel lesen"
            "Zettel lesen"
            "Zettel lesen"
            "Zettel lesen"
            "Laptop benutzen"
            "Zettel lesen"
            "Zettel lesen"
        for (Nummer -> Knopf : Knoepfe, Inhalt := Texte[Nummer]):
            Knopf.SetInteractionText(R13Text(Inhalt))

    # ---------------------------------------------------------------- Spieler
    Anmelden(Spieler:player):void =
        if (not HudVon[Spieler]):
            Neu:reihe13_hud = reihe13_hud{}
            Neu.Anzeigen(Spieler)
            if (set HudVon[Spieler] = Neu) {}

    SpaeterSpieler(Spieler:player):void =
        Anmelden(Spieler)
        spawn{Nachholen(Spieler)}

    # Wer spaeter kommt, landet im aktuellen Kapitel.
    Nachholen(Spieler:player)<suspends>:void =
        Sleep(3.0)
        if (Stand <> kapitel.Flugzeug):
            BringeHin(Spieler, 0)
            Taschenlampe.GrantItem(Spieler)

    SpielerWeg(Spieler:player):void =
        var Rest:[player]reihe13_hud = map{}
        for (Wer -> Hud : HudVon, Wer <> Spieler):
            if (set Rest[Wer] = Hud) {}
        set HudVon = Rest

    Alle():[]player = GetPlayspace().GetPlayers()

    Sage(Inhalt:string, Dauer:float)<suspends>:void =
        for (Hud : HudVon):
            Hud.Untertitel(Inhalt, Dauer)
        Sleep(Dauer)

    # Mehrere Saetze nacheinander, Dauer nach Textlaenge. Es redet immer nur einer.
    Rede(Zeilen:[]string)<suspends>:void =
        loop:
            if (not Redet?):
                break
            Sleep(0.1)
        set Redet = true
        for (Zeile : Zeilen):
            Lang:float = if (Testmodus?) then 0.8 else Max(2.6, Zeile.Length * 0.068) + 0.5
            for (Hud : HudVon):
                Hud.Untertitel(Zeile, Lang)
            Sleep(Lang)
        set Redet = false

    Rufe(Inhalt:string, Dauer:float):void =
        for (Hud : HudVon):
            Hud.Untertitel(Inhalt, Dauer)

    Aufgabe(Inhalt:string):void =
        for (Hud : HudVon):
            Hud.Aufgabe(Inhalt)

    Titel(Inhalt:string):void =
        for (Hud : HudVon):
            Hud.Gross(Inhalt)

    Blende(Ziel:float, Dauer:float)<suspends>:void =
        Schritte:int = 12
        var Start:float = 1.0 - Ziel
        for (Schritt := 1..Schritte):
            Anteil:float = (Schritt * 1.0) / (Schritte * 1.0)
            for (Hud : HudVon):
                Hud.SetzeSchwarz(Start + (Ziel - Start) * Anteil)
            Sleep(Dauer / 12.0)

    SpielTon(Ton:audio_player_device):void =
        for (Spieler : Alle()):
            Ton.Play(Spieler)

    Schrei():void =
        if (TonSchreie.Length > 0):
            var Nummer:int = GetRandomInt(0, TonSchreie.Length - 1)
            if (Nummer = LetzterSchrei, Anders := Mod[Nummer + 1, TonSchreie.Length]):
                set Nummer = Anders
            set LetzterSchrei = Nummer
            if (Ton := TonSchreie[Nummer]):
                SpielTon(Ton)

    # ---------------------------------------------------------------- Orte
    Startpunkt(Platz:int):vector3 =
        Seite:float = Platz * 0.9 - 1.35
        HausX:float = if (ImHaus?) then 4.4 else -14.0
        case (Stand):
            kapitel.Flugzeug => Ort(0, Platz * 1.4 - 2.1, -12.0, 1.0)
            kapitel.Wald => if (HatSchluessel?) then Ort(1, -7.2 + Platz * 0.5, 0.4 + Seite * 0.5, 1.4) else Ort(1, -5.0 + Platz * 0.5, -2.5 + Seite, 1.6)
            kapitel.Huette => Ort(5, HausX, Seite, 1.2)
            kapitel.Stollen => Ort(2, 0.9 + Platz * 0.7, 0.3, 1.1)
            kapitel.Kammern => Ort(6, 0.7 + Platz * 0.7, 0.0, 1.0)
            kapitel.Halle => Ort(3, 1.0, Seite, 1.0)
            kapitel.Schacht => Ort(7, 1.0 + Mod2(Platz) * 0.9, -1.9 + Platz * 0.3, 1.0)
            kapitel.Hoehle => Ort(4, -8.4, Seite, 1.6)
            kapitel.Flucht => FluchtStart(Platz)
            kapitel.Ende => Ort(0, Platz * 1.4 - 2.1, -12.0, 1.0)

    # 0 oder 1, damit zwei Spieler nebeneinander stehen
    Mod2(Zahl:int):int =
        if (Rest := Mod[Zahl, 2]) then Rest else 0

    FluchtStart(Platz:int):vector3 =
        if (FluchtNr = 0):
            Ort(6, 22.0 - Platz * 0.7, 0.0, 1.0)
        else if (FluchtNr = 1):
            StollenPunkt(16.8 - Platz * 0.7) + vector3{X := 0.0, Y := 0.0, Z := 90.0}
        else:
            Ort(1, 18.0 - Platz * 0.7, 0.4, 1.2)

    BringeHin(Spieler:player, Platz:int):void =
        Grad:float = if (Stand = kapitel.Flucht) then 180.0 else 0.0
        if (Figur := Spieler.GetFortCharacter[]):
            if (Figur.TeleportTo[Startpunkt(Platz), Drehung(Grad)]) {}

    AlleHin():void =
        for (Platz -> Spieler : Alle()):
            BringeHin(Spieler, Platz)

    Festhalten(An:logic):void =
        for (Spieler : Alle(), Figur := Spieler.GetFortCharacter[]):
            if (An?):
                Figur.PutInStasis(stasis_args{AllowTurning := false, AllowFalling := true, AllowEmotes := false})
            else:
                Figur.ReleaseFromStasis()

    Stelle(Ding:creative_prop, Punkt:vector3, Grad:float):void =
        if (Ding.TeleportTo[Punkt, Drehung(Grad)]) {}

    Weg(Ding:creative_prop):void =
        if (Ding.TeleportTo[Versteck(), Drehung(0.0)]) {}

    AllesVerstecken():void =
        Weg(WesenSteht)
        Weg(WesenGreift)
        Weg(MiaSitzt)
        Weg(MiaStarrt)
        Weg(MiaSteht)
        Weg(Hase)
        Weg(Zimmertuer)

    # Nach einer Jagd: Schreck kann mittendrin abgebrochen worden sein
    Aufraeumen():void =
        Weg(WesenSteht)
        Weg(WesenGreift)
        set SchreckLaeuft = false

    Licht(Lampen:[]customizable_light_device, An:logic):void =
        for (Lampe : Lampen):
            if (An?):
                Lampe.TurnOn()
            else:
                Lampe.TurnOff()

    Flackern(Lampen:[]customizable_light_device, Male:int)<suspends>:void =
        for (Mal := 1..Male):
            Licht(Lampen, false)
            Sleep(GetRandomFloat(0.12, 0.35))
            Licht(Lampen, true)
            Sleep(GetRandomFloat(0.15, 0.45))

    # Steht mindestens ein Spieler so nah am Punkt (Meter)?
    JemandBei(Punkt:vector3, Meter:float):logic =
        var Ja:logic = false
        for (Spieler : Alle(), Figur := Spieler.GetFortCharacter[]):
            if (DistanceXY(Figur.GetTransform().Translation, Punkt) < Meter * 100.0):
                set Ja = true
        Ja

    WarteAufSpieler(Punkt:vector3, Meter:float)<suspends>:void =
        loop:
            if (JemandBei(Punkt, Meter)?):
                break
            Sleep(0.2)

    # ---------------------------------------------------------------- Schreckmomente
    # Das Wesen reisst direkt vor dem Gesicht das Maul auf.
    GesichtSchreck(Spieler:player, Dauer:float)<suspends>:void =
        if (Figur := Spieler.GetFortCharacter[], not SchreckLaeuft?):
            set SchreckLaeuft = true
            Auge:vector3 = Figur.GetViewLocation()
            Blick:rotation = Figur.GetViewRotation()
            Vorn:vector3 = Blick.GetLocalForward()
            Flach:vector3 = vector3{X := Vorn.X, Y := Vorn.Y, Z := 0.0}
            if (Richtung := Flach.MakeUnitVector[], Gier := Blick.GetYawPitchRollDegrees()[0]):
                Nah:vector3 = Auge + Richtung * 125.0 - vector3{X := 0.0, Y := 0.0, Z := 215.0}
                Zurueck:rotation = MakeRotationFromYawPitchRollDegrees(Gier + 180.0, 0.0, 0.0)
                if (WesenGreift.TeleportTo[Nah, Zurueck]) {}
                Schrei()
                WesenGreift.MoveTo(Nah - Richtung * 45.0, Zurueck, 0.18)
                Sleep(Dauer)
            Weg(WesenGreift)
            set SchreckLaeuft = false

    # Mia steht ploetzlich hinter dir. Drehst du dich um, ist sie gleich weg.
    HinterDir(Spieler:player)<suspends>:void =
        if (Figur := Spieler.GetFortCharacter[], not SchreckLaeuft?):
            set SchreckLaeuft = true
            Blick:rotation = Figur.GetViewRotation()
            Vorn:vector3 = Blick.GetLocalForward()
            Flach:vector3 = vector3{X := Vorn.X, Y := Vorn.Y, Z := 0.0}
            if (Richtung := Flach.MakeUnitVector[], Gier := Blick.GetYawPitchRollDegrees()[0]):
                Punkt:vector3 = Figur.GetViewLocation() - Richtung * 260.0 - vector3{X := 0.0, Y := 0.0, Z := 105.0}
                if (MiaSteht.TeleportTo[Punkt, MakeRotationFromYawPitchRollDegrees(Gier, 0.0, 0.0)]) {}
                TonFluestern.Play(Spieler)
                if (Hud := HudVon[Spieler]):
                    Hud.Untertitel("„Hinter dir.“", 2.5)
                Sleep(3.5)
            Weg(MiaSteht)
            set SchreckLaeuft = false

    Lichtaussetzer()<suspends>:void =
        SpielTon(TonKnarren)
        Flackern(LichtStollen, 3)
        Flackern(LichtKammern, 2)
        Flackern(LichtHalle, 3)
        SpielTon(TonHerz)

    # Es klopft dreimal, ganz nah.
    Klopfen()<suspends>:void =
        SpielTon(TonKlopfen)
        Rufe("Klopf. Klopf. Klopf.", 2.5)
        Sleep(3.0)

    # Die Trillerpfeife des Schaffners.
    Pfeife()<suspends>:void =
        SpielTon(TonPfeife)
        Rufe("Irgendwo im Dunkeln: „Die Fahrkarten, bitte.“", 3.0)
        Sleep(3.0)

    # Verteilt ueber das ganze Spiel Schrecken, nie zweimal dieselbe Art hintereinander.
    SchreckRegie()<suspends>:void =
        loop:
            Pause:float = if (Testmodus?) then 10.0 else GetRandomFloat(SchreckPauseKurz, SchreckPauseLang)
            Sleep(Pause)
            if (Stand = kapitel.Hoehle or Stand = kapitel.Flucht or Stand = kapitel.Ende):
                break
            Spieler:[]player = Alle()
            if (Spieler.Length > 0, Opfer := Spieler[GetRandomInt(0, Spieler.Length - 1)]):
                var Art:int = GetRandomInt(0, 4)
                if (Art = LetzterSchreck, Anders := Mod[Art + 1, 5]):
                    set Art = Anders
                set LetzterSchreck = Art
                if (Art = 0):
                    GesichtSchreck(Opfer, 0.7)
                else if (Art = 1):
                    HinterDir(Opfer)
                else if (Art = 2):
                    Lichtaussetzer()
                else if (Art = 3):
                    Klopfen()
                else:
                    Pfeife()

    # Wer aus dem Wald laeuft oder unter die Map faellt, kommt zurueck.
    GrenzWache()<suspends>:void =
        loop:
            Sleep(1.0)
            for (Platz -> Spieler : Alle(), Figur := Spieler.GetFortCharacter[]):
                Punkt:vector3 = Figur.GetTransform().Translation
                Tief:float = Ort(0, 0.0, 0.0, -6.0).Z
                if (Punkt.Z < Tief):
                    BringeHin(Spieler, Platz)
                else if (Stand = kapitel.Wald, DistanceXY(Punkt, Ort(1, 8.0, 0.0, 0.0)) > 2700.0):
                    BringeHin(Spieler, Platz)
                    if (Hud := HudVon[Spieler]):
                        Hud.Untertitel("Der Nebel führt dich zurück.", 3.0)
                else if (Stand = kapitel.Huette, DistanceXY(Punkt, Ort(5, 4.0, 0.0, 0.0)) > 2400.0):
                    BringeHin(Spieler, Platz)
                    if (Hud := HudVon[Spieler]):
                        Hud.Untertitel("Der Nebel führt dich zurück.", 3.0)

    # ---------------------------------------------------------------- Kapitel 1: Flugzeug
    KapitelFlugzeug()<suspends>:void =
        set Stand = kapitel.Flugzeug
        for (Hud : HudVon):
            Hud.SetzeSchwarz(1.0)
        AlleHin()
        Festhalten(true)
        Licht(LichtFlugzeug, true)
        Licht(LichtFeuerFenster, false)
        Stelle(MiaSitzt, Ort(0, -0.10, 1.47, 0.51), 0.0)
        Stelle(Hase, Ort(0, 0.13, 1.42, 0.64), -66.0)
        for (Spieler : Alle()):
            FlugKamera.AddTo(Spieler)
        SpielTon(TonMotor)
        Titel("REIHE 13")
        Rufe("Achtung: Horror mit lauten Schreckmomenten und flackerndem Licht.", 4.0)
        Sleep(4.0)
        Titel("")
        Blende(0.0, 2.0)
        if (not Testmodus?):
            SpielTon(TonGong)
            Rede(array{"Nachtflug 1313. Nur noch vierzig Minuten bis nach Hause.", "Mia: „Bist du noch wach?“", "Du: „Jetzt schon.“", "Mia: „Weißt du noch, letztes Jahr? Du hast gesagt, du fliegst mit mir.“", "Du: „Ich bin doch hier, Mia.“", "Mia: „Ja. Jetzt bist du hier.“"})
            SpielTon(TonKnarren)
            Flackern(LichtFlugzeug, 2)
            Rede(array{"Mia: „Herr Löffel hat Angst. Er sagt, da draußen fliegt jemand mit.“", "Durchsage: „Wir fliegen durch leichte Turbulenzen. Bitte bleiben Sie angeschnallt.“", "Mia: „Das war nicht der Pilot.“", "Du: „Wer denn sonst?“", "Mia: „Der Mann, der die Fahrkarten will.“", "Mia: „Er zählt die Reihen. Zehn. Elf. Zwölf.“", "Mia: „Er sagt, Reihe 13 kommt nie an.“"})
        SpielTon(TonKnarren)
        Flackern(LichtFlugzeug, 4)
        Licht(LichtFlugzeug, false)
        Sage("...", 1.6)
        # Schreck 1: Licht weg, Feuer am Fenster, Mia starrt dich an
        Weg(MiaSitzt)
        Stelle(MiaStarrt, Ort(0, -0.10, 1.47, 0.51), 0.0)
        Licht(LichtFeuerFenster, true)
        Schrei()
        Rufe("Mia: „Du hast versprochen, dass du mich nicht loslässt.“", 3.5)
        Sleep(2.2)
        SpielTon(TonAbsturz)
        for (Mal := 1..5):
            Licht(LichtFeuerFenster, false)
            Sleep(0.12)
            Licht(LichtFeuerFenster, true)
            Sleep(0.25)
        Blende(1.0, 0.6)
        Sleep(3.0)
        AllesVerstecken()
        Licht(LichtFeuerFenster, false)
        for (Spieler : Alle()):
            FlugKamera.RemoveFrom(Spieler)
        Festhalten(false)

    # ---------------------------------------------------------------- Kapitel 2: Wald
    KapitelWald()<suspends>:void =
        set Stand = kapitel.Wald
        AlleHin()
        for (Spieler : Alle()):
            Taschenlampe.GrantItem(Spieler)
        Stelle(Hase, Ort(1, 13.5, 1.6, -0.10), 170.0)
        for (Nummer := 0..2):
            KnopfAn(Nummer)
        KnopfAn(31)
        KnopfAn(32)
        KnopfAn(49)
        Aufgabe("Finde Mias Spuren: 0 / 5")
        Blende(0.0, 2.5)
        Rede(array{"Mein Kopf ... Mia? Mia!", "Ihr Platz ist leer. Der Gurt ist noch zu.", "Hier ist niemand. Keine Passagiere. Keine Stewardess. Nur Koffer.", "Ich muss sie finden. Vielleicht hat sie Spuren hinterlassen."})
        loop:
            if (Spuren >= 5, not Redet?):
                break
            Sleep(0.3)
        Aufgabe("Folge der Stimme zum Stollen")
        SpielTon(TonFluestern)
        Rede(array{"Mia, weit weg: „Hier unten ist es warm ...“"})
        # Mia steht hinter dem Gitter und verschwindet, sobald man nah genug ist
        WarteAufRuhe()
        set SchreckLaeuft = true
        Stelle(MiaSteht, Ort(1, 24.0, 0.4, 0.45), 180.0)
        WarteAufSpieler(Ort(1, 21.5, 0.4, 0.5), 4.0)
        SpielTon(TonFluestern)
        Sleep(1.0)
        Weg(MiaSteht)
        set SchreckLaeuft = false
        SpielTon(TonMetall)
        Rede(array{"Mia! Warte!", "Das Gitter ist abgeschlossen. Sie kann da gar nicht durchgegangen sein.", "Am Gitter hängt ein Zettel: „Betreten verboten. Schlüssel beim Förster.“", "Hinter dem Wrack stand ein Wegweiser."})
        Aufgabe("Geh am Wrack vorbei zum Wegweiser")
        # Auf dem Rueckweg steht es ploetzlich mitten im Weg
        WarteAufSpieler(Ort(1, 7.0, -2.3, 0.0), 2.5)
        WarteAufRuhe()
        Stelle(WesenSteht, Ort(1, -3.0, -2.0, 0.0), 0.0)
        SpielTon(TonPfeife)
        Rufe("„Die Fahrkarten, bitte.“", 2.5)
        Sleep(2.2)
        Weg(WesenSteht)
        SpielTon(TonHerz)
        Rede(array{"Was war das? Es trug eine Mütze. Wie ein Schaffner."})
        WarteAufSpieler(Ort(1, -8.0, 0.4, 0.0), 1.9)
        Blende(1.0, 1.0)
        Weg(Hase)

    WarteAufRuhe()<suspends>:void =
        loop:
            if (not SchreckLaeuft?):
                break
            Sleep(0.1)

    # Gestalt zwischen den Baeumen, nur kurz zu sehen.
    GestaltImWald()<suspends>:void =
        Stelle(WesenSteht, Ort(1, 16.5, 5.2, -0.12), 227.0)
        SpielTon(TonKnarren)
        Sleep(1.6)
        Weg(WesenSteht)
        SpielTon(TonHerz)

    # ---------------------------------------------------------------- Kapitel 3: Forsthaus
    KapitelHuette()<suspends>:void =
        set Stand = kapitel.Huette
        AlleHin()
        Licht(LichtHuette, false)
        for (Nummer := 10..16):
            KnopfAn(Nummer)
        KnopfAus(13)
        KnopfAn(50)
        KnopfAn(51)
        Aufgabe("Schau dich im Forsthaus um")
        Blende(0.0, 2.0)
        Rede(array{"Das Forsthaus. Die Tür steht offen.", "Hallo? Ist jemand da? Wir hatten einen Unfall!"})
        WarteAufSpieler(Ort(5, 2.5, 0.0, 0.0), 2.4)
        SpielTon(TonKnarren)
        Rede(array{"Der Ofen ist noch warm. Aber hier war seit Monaten niemand.", "Ein Funkgerät! Aber kein Strom.", "Draußen im Schuppen steht ein Generator. Der braucht Benzin."})
        if (not GeneratorAn?):
            Aufgabe("Finde Benzinkanister: {Kanister} / 2, dann starte den Generator im Schuppen")
        loop:
            if (GeneratorAn?, not Redet?):
                break
            Sleep(0.3)
        Licht(LichtHuette, true)
        KnopfAn(13)
        Aufgabe("Benutze das Funkgerät im Haus")
        Rede(array{"Im Haus geht das Licht an. Da stand gerade jemand am Fenster."})
        loop:
            if (FunkBenutzt?):
                break
            Sleep(0.2)
        SpielTon(TonFunk)
        Rede(array{"Du: „Hallo? Hier ist ... wir sind abgestürzt! Flug 1313!“", "Funk: „Hier Rettungsleitstelle. Wiederholen Sie die Flugnummer.“", "Du: „1313! Meine kleine Schwester ist weg. Sie heißt Mia.“", "Funk: „Das ist nicht lustig. Flug 1313 ist vor genau einem Jahr verschwunden.“", "Du: „Nein. Ich war eben noch da drin!“", "Funk: „Sie standen auf der Liste. Sitz 13B. Aber Sie sind nie eingestiegen.“"})
        Flackern(LichtHuette, 3)
        SpielTon(TonFunk)
        Rede(array{"Funk: „...“", "Mia, im Funk: „Mach das Licht aus. Er sieht das Licht.“"})
        # Belagerung: es laeuft um das Haus. Drinnen ist man sicher.
        set ImHaus = true
        Licht(LichtHuette, false)
        Aufgabe("Bleib im Haus! Es läuft draußen herum")
        SpielTon(TonKlopfen)
        for (Platz -> Spieler : Alle(), Figur := Spieler.GetFortCharacter[]):
            if (not DrinImHaus(Figur.GetTransform().Translation)?):
                BringeHin(Spieler, Platz)
        Stelle(WesenSteht, Ort(5, -2.0, -5.2, 0.0), 0.0)
        race:
            WesenLaeuft(RundeHuette(), WesenTempo)
            WesenFaengt()
            Belagerung()
        Aufraeumen()
        Sleep(2.0)
        # Alles still, dann der grosse Schreck
        if (Einer := Naechster(Ort(5, 3.0, 0.0, 0.0))?):
            GesichtSchreck(Einer, 0.8)
        Licht(LichtHuette, true)
        for (Nummer := 35..37):
            KnopfAn(Nummer)
        Aufgabe("Öffne den Tresor im Schlafzimmer. Der Zettel im Haus verrät den Code")
        Rede(array{"Es ist weg. Ich muss hier raus.", "Der Förster muss den Schlüssel für das Gitter haben. Nebenan steht ein Tresor."})
        loop:
            if (HatSchluessel?, not Redet?):
                break
            Sleep(0.3)
        Aufgabe("Geh den Weg zurück zum Stollen")
        WarteAufSpieler(Ort(5, -13.0, 0.0, 0.0), 2.4)
        Blende(1.0, 1.0)

    DrinImHaus(Punkt:vector3):logic =
        Ecke:vector3 = Ort(5, 0.0, 3.2, 0.0)
        Gegen:vector3 = Ort(5, 9.0, -3.2, 0.0)
        if (Punkt.X > Ecke.X, Punkt.X < Gegen.X, Punkt.Y > Ecke.Y, Punkt.Y < Gegen.Y) then true else false

    Belagerung()<suspends>:void =
        Sleep(5.0)
        Rufe("Von draußen: „Die Fahrkarten, bitte.“", 3.0)
        Sleep(8.0)
        SpielTon(TonKlopfen)
        Rufe("Es klopft an der Wand. Direkt neben dir.", 3.0)
        Sleep(8.0)
        SpielTon(TonFluestern)
        Rufe("Mia, draußen: „Mach auf. Mir ist kalt.“", 3.5)
        Sleep(7.0)
        Rufe("Mia, ganz leise in deinem Ohr: „Das bin nicht ich.“", 3.5)
        Sleep(8.0)
        SpielTon(TonPfeife)
        Sleep(5.0)

    RundeHuette():[]vector3 =
        array{Ort(5, 11.0, -5.2, 0.0), Ort(5, 11.0, 5.2, 0.0), Ort(5, -2.0, 5.2, 0.0), Ort(5, -2.0, -5.2, 0.0)}

    # ---------------------------------------------------------------- Zurueck am Gitter
    KapitelGitter()<suspends>:void =
        set Stand = kapitel.Wald
        AlleHin()
        KnopfAn(34)
        Aufgabe("Schließ das Gitter am Stollen auf")
        Blende(0.0, 1.5)
        Rede(array{"Die Feuer brennen noch. Aber das Wrack ... es sieht viel älter aus.", "Moos auf den Sitzen. Rost am Rumpf. Als läge es seit einem Jahr hier."})
        loop:
            if (GitterOffen?):
                break
            Sleep(0.2)
        SpielTon(TonMetall)
        Offen:transform = Gitter.GetTransform()
        Gitter.MoveTo(Offen.Translation - vector3{X := 0.0, Y := 0.0, Z := 280.0}, Offen.Rotation, 2.0)
        Rede(array{"Mia, tief unten: „Beeil dich. Der Zug fährt gleich.“"})
        Aufgabe("Geh in den Stollen")
        WarteAufSpieler(Ort(1, 23.4, 0.4, 0.5), 2.2)
        Blende(1.0, 1.0)

    # ---------------------------------------------------------------- Kapitel 4: Stollen
    KapitelStollen()<suspends>:void =
        set Stand = kapitel.Stollen
        AlleHin()
        Licht(LichtStollen, true)
        KnopfAn(52)
        Aufgabe("Geh tiefer in den Stollen")
        Blende(0.0, 1.5)
        Rede(array{"Wer hat das hier gegraben? An den Balken steht überall dieselbe Zahl. 13.", "Auf dem Boden liegen Schwellen. Hier fuhr einmal eine Grubenbahn."})
        WarteAufSpieler(StollenPunkt(7.0), 1.6)
        # Schreck: es steht hinten im Gang und kommt mit jedem Flackern naeher
        for (Schritt := 0..3):
            Licht(LichtStollen, false)
            SpielTon(TonKnarren)
            Sleep(0.5)
            Stelle(WesenSteht, StollenPunkt(19.0 - Schritt * 2.6), 180.0)
            Licht(LichtStollen, true)
            Sleep(1.1 - Schritt * 0.2)
        Licht(LichtStollen, false)
        Weg(WesenSteht)
        SpielTon(TonHerz)
        Sleep(1.4)
        Licht(LichtStollen, true)
        Rede(array{"Es ist weg.", "Mia: „Zählst du mit? Bei 13 musst du die Augen zumachen.“"})
        # Zweiter Schreck genau dann, wenn man sich sicher fuehlt
        WarteAufSpieler(StollenPunkt(17.0), 1.6)
        if (Vorderster := Naechster(StollenPunkt(17.0))?):
            GesichtSchreck(Vorderster, 0.9)
        WarteAufSpieler(StollenPunkt(20.6), 1.7)
        Blende(1.0, 0.8)

    # Der Stollen schlaengelt sich, das ist dieselbe Kurve wie im Modell.
    StollenPunkt(X:float):vector3 =
        Ort(2, X, 1.1 * Sin(X * 0.17), 0.14)

    Naechster(Punkt:vector3):?player =
        var Bester:?player = false
        var Weite:float = 1000000.0
        for (Spieler : Alle(), Figur := Spieler.GetFortCharacter[]):
            Abstand:float = DistanceXY(Figur.GetTransform().Translation, Punkt)
            if (Abstand < Weite):
                set Weite = Abstand
                set Bester = option{Spieler}
        Bester

    # ---------------------------------------------------------------- Kapitel 5: Schlafkammern
    KapitelKammern()<suspends>:void =
        set Stand = kapitel.Kammern
        AlleHin()
        Licht(LichtKammern, true)
        # Ziffern gibt es erst, wenn das Raetsel im Raum geloest ist
        for (Nummer := 21..24):
            KnopfAn(Nummer)
        for (Nummer := 38..48):
            KnopfAn(Nummer)
        for (Nummer := 53..57):
            KnopfAn(Nummer)
        Aufgabe("Finde 3 Ziffern für die Stahltür: 0 / 3")
        Blende(0.0, 1.5)
        Rede(array{"Ein Gang. Tief unter der Erde. Und an jeder Tür steht 13.", "Am Ende ist eine Stahltür mit drei Rädern. Ich brauche den Code.", "Moment. Diese Räume ... die kenne ich."})
        spawn{ZimmerFalle()}
        # Im Krankenzimmer liegt jemand im letzten Bett
        race:
            KrankenzimmerSchreck()
            loop:
                if (CodeRichtig?):
                    break
                Sleep(0.3)
        loop:
            if (CodeRichtig?, not Redet?):
                break
            Sleep(0.3)
        Aufraeumen()
        # Die Lampen gehen eine nach der anderen aus, vom Eingang her
        SpielTon(TonMetall)
        Rufe("Die Tür geht auf. Hinter dir geht das Licht aus.", 3.0)
        Offen:transform = Stahltuer.GetTransform()
        Stahltuer.MoveTo(Offen.Translation + vector3{X := 0.0, Y := 0.0, Z := 240.0}, Offen.Rotation, 3.0)
        Aufgabe("Geh durch die Stahltür")
        for (Lampe : LichtKammern):
            Lampe.TurnOff()
            SpielTon(TonKlopfen)
            Sleep(1.1)
        Stelle(WesenSteht, Ort(6, 2.0, 0.0, 0.0), 0.0)
        SpielTon(TonPfeife)
        WarteAufSpieler(Ort(6, 28.2, 0.0, 0.0), 1.4)
        Weg(WesenSteht)
        Blende(1.0, 0.8)

    KrankenzimmerSchreck()<suspends>:void =
        WarteAufSpieler(Ort(6, 13.2, -3.4, 0.0), 1.9)
        SpielTon(TonFluestern)
        Rufe("Hinter dem Vorhang atmet jemand.", 2.5)
        Sleep(3.0)
        if (Einer := Naechster(Ort(6, 13.2, -3.4, 0.0))?):
            Flackern(LichtKammern, 2)
            GesichtSchreck(Einer, 0.8)
        Sleep(Inf)

    # ---------------------------------------------------------------- Kapitel 6: Kofferhalle
    KapitelHalle()<suspends>:void =
        set Stand = kapitel.Halle
        AlleHin()
        Licht(LichtHalle, true)
        KnopfAn(3)
        KnopfAn(4)
        KnopfAn(5)
        KnopfAn(6)
        KnopfAn(7)
        KnopfAn(30)
        KnopfAn(58)
        Aufgabe("Finde Mias Koffer und 3 Sicherungen: 0 / 3")
        Blende(0.0, 1.5)
        Rede(array{"Koffer. Hunderte. Jeder von einem anderen Flug.", "1954. 1971. 1988. Er sammelt sie. Seit über hundert Jahren.", "Irgendwo hier muss auch Mias Koffer sein. Er ist klein und rot."})
        Rufe("Es sucht dich. Bleib von ihm weg!", 3.5)
        Stelle(WesenSteht, Ort(3, 25.0, 0.0, 0.0), 180.0)
        race:
            WesenLaeuft(RundeHalle(), WesenTempo)
            WesenFaengt()
            loop:
                if (TorOffen?):
                    break
                Sleep(0.3)
        Aufraeumen()
        SpielTon(TonMetall)
        Tor:vector3 = HallenTor.GetTransform().Translation
        TorBlick:rotation = HallenTor.GetTransform().Rotation
        HallenTor.MoveTo(Tor + vector3{X := 0.0, Y := 0.0, Z := 260.0}, TorBlick, 2.5)
        Aufgabe("Geh durch das Tor")
        WarteAufSpieler(Ort(3, 25.4, 0.0, 0.0), 1.8)
        Blende(1.0, 1.0)

    # Runde durch die drei Gaenge zwischen den Regalen.
    RundeHalle():[]vector3 =
        array{Ort(3, 25.0, 4.4, 0.0), Ort(3, 13.0, 4.4, 0.0), Ort(3, 1.4, 4.4, 0.0), Ort(3, 1.4, 0.0, 0.0), Ort(3, 13.0, 0.0, 0.0), Ort(3, 25.0, 0.0, 0.0), Ort(3, 25.0, -4.4, 0.0), Ort(3, 13.0, -4.4, 0.0), Ort(3, 1.4, -4.4, 0.0), Ort(3, 1.4, 0.0, 0.0), Ort(3, 13.0, 0.0, 0.0), Ort(3, 25.0, 0.0, 0.0)}

    # Einmal alle Punkte ab, von dort wo es gerade steht.
    WesenGeht(Punkte:[]vector3, Tempo:float)<suspends>:void =
        for (Nach : Punkte):
            Von:vector3 = WesenSteht.GetTransform().Translation
            Strecke:float = DistanceXY(Von, Nach)
            if (Strecke > 20.0):
                Richtung:vector3 = Nach - Von
                Gier:float = RadiansToDegrees(ArcTan(Richtung.Y, Richtung.X))
                Schau:rotation = MakeRotationFromYawPitchRollDegrees(Gier, 0.0, 0.0)
                WesenSteht.MoveTo(Von, Schau, 0.15)
                WesenSteht.MoveTo(Nach, Schau, Strecke / Max(Tempo, 50.0))

    # Laeuft die Runde immer weiter. Kurze Pause am Anfang, damit man weglaufen kann.
    WesenLaeuft(Punkte:[]vector3, Tempo:float)<suspends>:void =
        Sleep(6.0)
        loop:
            WesenGeht(Punkte, Tempo)
            SpielTon(TonKnarren)
            Sleep(0.5)

    WesenFaengt()<suspends>:void =
        Sleep(6.0)
        loop:
            Sleep(0.1)
            Hier:vector3 = WesenSteht.GetTransform().Translation
            for (Platz -> Spieler : Alle(), Figur := Spieler.GetFortCharacter[]):
                if (DistanceXY(Figur.GetTransform().Translation, Hier) < FangAbstand):
                    set Gefangen += 1
                    GesichtSchreck(Spieler, 0.9)
                    BringeHin(Spieler, Platz)
                    if (Hud := HudVon[Spieler]):
                        Hud.Untertitel("Du wachst am Eingang wieder auf. Es spielt mit dir.", 3.5)

    # ---------------------------------------------------------------- Kapitel 7: Schacht 13
    KapitelSchacht()<suspends>:void =
        set Stand = kapitel.Schacht
        AlleHin()
        Licht(LichtSchacht, true)
        for (Nummer := 26..28):
            KnopfAn(Nummer)
        KnopfAn(29)
        KnopfAn(59)
        Aufgabe("Öffne 3 Ventile, damit der Aufzug Druck bekommt: 0 / 3")
        Blende(0.0, 1.5)
        Rede(array{"Schacht 13. Hier unten hat es angefangen.", "Der Aufzug läuft mit Dampf. An den Rohren sind rote Lampen, da müssen die Ventile sein."})
        Rufe("Es ist mit dir hier drin.", 3.0)
        Stelle(WesenSteht, Ort(7, 22.5, 1.5, 0.0), 180.0)
        race:
            WesenLaeuft(RundeSchacht(), WesenTempo * 0.9)
            WesenFaengt()
            loop:
                if (AufzugAn?):
                    break
                Sleep(0.3)
        Aufraeumen()
        SpielTon(TonMetall)
        Rufe("Der Aufzug fährt. Nach unten. Immer weiter nach unten.", 4.0)
        Blende(1.0, 2.5)
        Rede(array{"Mia: „Weißt du, warum du dich nicht an den Einstieg erinnerst?“", "Mia: „Weil du damals nicht da warst.“"})

    RundeSchacht():[]vector3 =
        array{Ort(7, 22.5, 4.5, 0.0), Ort(7, 19.5, 4.5, 0.0), Ort(7, 19.5, 7.5, 0.0), Ort(7, 13.5, 7.5, 0.0), Ort(7, 13.5, 1.5, 0.0), Ort(7, 10.5, 1.5, 0.0), Ort(7, 10.5, -7.5, 0.0), Ort(7, 7.5, -7.5, 0.0), Ort(7, 7.5, -4.5, 0.0), Ort(7, 4.5, -4.5, 0.0), Ort(7, 4.5, 7.5, 0.0), Ort(7, 19.5, 7.5, 0.0), Ort(7, 19.5, -1.5, 0.0), Ort(7, 13.5, -1.5, 0.0), Ort(7, 19.5, -1.5, 0.0), Ort(7, 19.5, 4.5, 0.0), Ort(7, 22.5, 4.5, 0.0), Ort(7, 22.5, 1.5, 0.0)}

    # ---------------------------------------------------------------- Kapitel 8: Hoehle
    KapitelHoehle()<suspends>:void =
        set Stand = kapitel.Hoehle
        AlleHin()
        Licht(LichtHoehle, true)
        Stelle(MiaSitzt, Ort(4, -0.02, 0.48, 1.63), 0.0)
        Aufgabe("Geh zu Mia")
        Blende(0.0, 3.0)
        Rede(array{"Sitze. Von jedem Flug, der nie angekommen ist."})
        WarteAufSpieler(Ort(4, 0.0, 0.0, 1.0), 4.5)
        Rede(array{"Mia: „Du hast mich gefunden.“", "Du: „Komm, wir gehen nach Hause.“"})
        HoehlenSchreck()
        Rede(array{"Mia: „Hast du ihn gesehen? Er war mal ein Mensch.“", "Mia: „Er war der Schaffner der Grubenbahn. 1913. Sein Zug kam nie wieder hoch.“", "Mia: „Dreizehn Reihen. Alle Plätze voll. Nur seiner blieb leer, weil er ausgestiegen war.“", "Mia: „Seitdem sucht er Leute, die auch nicht da waren. So wie du.“"})
        if (ListeGelesen?):
            Rede(array{"Die Liste. Auf 13A saß heute niemand."})
        Rede(array{"Mia: „Ich bin vor einem Jahr geflogen. Allein. Du kamst zu spät zum Flughafen.“", "Du: „Ich habe verschlafen. Ich habe nur verschlafen, Mia.“", "Mia: „Ich weiß. Ich war dir nie böse.“", "Mia: „Er hat meine Stimme genommen, damit du zu ihm kommst. Er braucht jemanden für 13B.“", "Mia: „Nimmst du mich mit? Oder lässt du mich los?“"})
        Aufgabe("Entscheide dich")
        KnopfAn(8)
        KnopfAn(9)
        if (Seiten >= 5):
            Rufe("Du kennst seinen Namen. Du könntest ihn rufen.", 5.0)
            KnopfAn(33)
        loop:
            if (Wahl > 0):
                break
            Sleep(0.2)
        KnopfAus(8)
        KnopfAus(9)
        KnopfAus(33)
        if (Wahl = 1):
            EndeLoslassen()
        else if (Wahl = 2):
            EndeMitnehmen()
        else:
            EndeName()

    # Der grosse Schreck: Licht aus, Mia weg, Stille - und dann ist es direkt vor dir.
    HoehlenSchreck()<suspends>:void =
        SpielTon(TonKnarren)
        Flackern(LichtHoehle, 3)
        Licht(LichtHoehle, false)
        Weg(MiaSitzt)
        Sleep(1.4)
        Licht(LichtHoehle, true)
        Rufe("Mia?", 2.0)
        SpielTon(TonHerz)
        Sleep(2.6)
        SpielTon(TonPfeife)
        Rufe("Ganz nah: „Die Fahrkarten, bitte.“", 2.2)
        Sleep(2.4)
        Licht(LichtHoehle, false)
        Sleep(1.6)
        Licht(LichtHoehle, true)
        for (Spieler : Alle()):
            GesichtSchreck(Spieler, 1.1)
        Licht(LichtHoehle, false)
        Sleep(1.5)
        Stelle(MiaSitzt, Ort(4, -0.02, 0.48, 1.63), 0.0)
        Licht(LichtHoehle, true)

    # ---------------------------------------------------------------- Flucht durch die alten Orte
    EndeLoslassen()<suspends>:void =
        Stelle(Hase, Ort(4, 0.20, 0.45, 1.75), 0.0)
        Rede(array{"Du legst ihr Herrn Löffel in den Schoß.", "Du: „Ich hätte da sein müssen.“", "Mia: „Du bist doch gekommen. Nur ein bisschen später.“", "Mia: „Danke. Jetzt hat Herr Löffel keine Angst mehr.“"})
        Weg(MiaSitzt)
        Weg(Hase)
        SpielTon(ErsterSchrei())
        Licht(LichtHoehle, false)
        Rede(array{"Mia, von überall: „Er ist wütend. Lauf! Dreh dich nicht um!“"})
        Blende(1.0, 0.5)
        set Stand = kapitel.Flucht
        Aufgabe("LAUF!")
        Licht(LichtKammern, true)
        Licht(LichtStollen, true)
        FluchtStrecke(0, FluchtKammern(), Ort(6, 1.0, 0.0, 0.0))
        FluchtStrecke(1, FluchtStollen(), StollenPunkt(1.4))
        FluchtStrecke(2, FluchtWald(), Ort(1, -8.0, 0.0, 0.0))
        set Stand = kapitel.Ende
        AlleHin()
        Aufgabe("")
        Rede(array{"Es wird hell. Zum ersten Mal in dieser Nacht.", "Die Pfeife ist verstummt.", "Die Retter finden dich im Morgengrauen auf der Straße.", "„Wie kommen Sie hierher?“, fragen sie. „Hier ist doch seit einem Jahr nichts mehr.“", "In deiner Hand liegt eine Bordkarte. Sitz 13B. Nicht entwertet.", "Auf der Rückseite steht in Kinderschrift: „Guten Flug.“"})
        Titel("ENDE 1: LOSGELASSEN")
        Sleep(5.0)
        Schluss()

    ErsterSchrei():audio_player_device =
        if (Ton := TonSchreie[0]) then Ton else TonAbsturz

    FluchtKammern():[]vector3 =
        array{Ort(6, 26.2, 0.0, 0.0), Ort(6, 1.0, 0.0, 0.0)}

    FluchtStollen():[]vector3 =
        for (Schritt := 0..9):
            StollenPunkt(20.4 - Schritt * 2.1)

    FluchtWald():[]vector3 =
        array{Ort(1, 21.5, 0.4, -0.12), Ort(1, 18.5, 0.4, -0.15), Ort(1, 16.0, 0.5, 0.01), Ort(1, 13.0, 0.8, -0.19), Ort(1, 10.0, -1.0, -0.22), Ort(1, 7.4, -2.3, -0.22), Ort(1, 4.0, -2.6, -0.35), Ort(1, 1.0, -2.8, -0.37), Ort(1, -2.0, -2.6, 0.01), Ort(1, -5.0, -1.6, 0.09), Ort(1, -8.0, 0.0, -0.01)}

    # Laufen bis zum Ziel. Erwischt es jemanden, starten alle diese Strecke neu.
    FluchtStrecke(Nummer:int, Punkte:[]vector3, Ziel:vector3)<suspends>:void =
        set FluchtNr = Nummer
        loop:
            set Geschafft = false
            Aufraeumen()
            AlleHin()
            if (Anfang := Punkte[0]):
                Stelle(WesenSteht, Anfang, 180.0)
            Blende(0.0, 0.3)
            SpielTon(TonHerz)
            race:
                block:
                    Sleep(1.5)
                    Schrei()
                    WesenGeht(Punkte, FluchtTempo)
                    Sleep(3.0)
                FluchtFang()
                block:
                    WarteAufSpieler(Ziel, 2.0)
                    set Geschafft = true
            if (Geschafft?):
                break
            set Gefangen += 1
            if (Einer := Naechster(WesenSteht.GetTransform().Translation)?):
                GesichtSchreck(Einer, 0.7)
            Blende(1.0, 0.2)
            Rufe("Mia: „Nein! Noch mal! Lauf!“", 2.0)
            Sleep(1.0)
        Aufraeumen()
        Blende(1.0, 0.3)

    FluchtFang()<suspends>:void =
        loop:
            if (JemandBei(WesenSteht.GetTransform().Translation, FangAbstand / 100.0)?):
                break
            Sleep(0.1)

    EndeMitnehmen()<suspends>:void =
        Rede(array{"Du nimmst ihre Hand. Sie ist eiskalt.", "Mia: „Dann bleibst du also.“"})
        set Stand = kapitel.Ende
        Weg(MiaSitzt)
        Stelle(MiaStarrt, Ort(4, -0.02, 0.48, 1.63), 0.0)
        SpielTon(TonHerz)
        Sleep(1.8)
        Weg(MiaStarrt)
        for (Spieler : Alle()):
            GesichtSchreck(Spieler, 0.8)
        Blende(1.0, 0.3)
        Sleep(2.5)
        # Man wacht wieder im Flugzeug auf
        AlleHin()
        Festhalten(true)
        Licht(LichtFlugzeug, true)
        Stelle(MiaSitzt, Ort(0, -0.10, 1.47, 0.51), 0.0)
        Stelle(Hase, Ort(0, 0.13, 1.42, 0.64), -66.0)
        for (Spieler : Alle()):
            FlugKamera.AddTo(Spieler)
        SpielTon(TonMotor)
        Blende(0.0, 2.0)
        SpielTon(TonGong)
        Rede(array{"Nachtflug 1313. Nur noch vierzig Minuten bis nach Hause.", "Mia: „Bist du noch wach?“", "Du: „Jetzt schon.“", "Mia: „Die Fahrkarte, bitte.“"})
        Weg(MiaSitzt)
        Stelle(MiaStarrt, Ort(0, -0.10, 1.47, 0.51), 0.0)
        Schrei()
        Sleep(0.8)
        Blende(1.0, 0.1)
        Titel("ENDE 2: REIHE 13 KOMMT NIE AN")
        Sleep(5.0)
        for (Spieler : Alle()):
            FlugKamera.RemoveFrom(Spieler)
        Festhalten(false)
        Schluss()

    # Geheimes Ende: nur wer alle fuenf Aufzeichnungen gelesen hat.
    EndeName()<suspends>:void =
        Licht(LichtHoehle, false)
        Sleep(1.0)
        Stelle(WesenSteht, Ort(4, 3.6, 0.0, 0.3), 180.0)
        Licht(LichtHoehle, true)
        SpielTon(TonHerz)
        Rede(array{"Du: „Konrad Vahl!“", "Es bleibt stehen. Zum ersten Mal ist es ganz still.", "Du: „Konrad Vahl, Schaffner der Grubenbahn. Sie sind ausgestiegen, um ein Kind zu holen, das auf dem Bahnsteig stand.“", "Du: „Sie haben niemanden im Stich gelassen. Es war nicht Ihre Schuld.“", "Es nimmt die Mütze ab.", "Der Schaffner: „Dann ... ist der Zug jetzt vollständig?“", "Mia: „Ja. Sie können abfahren.“"})
        SpielTon(TonPfeife)
        Sleep(2.0)
        Weg(WesenSteht)
        Rede(array{"Über dir öffnet sich ein Gurt. Dann noch einer. Dann alle.", "Mia: „Und du? Du schläfst nie wieder ein, wenn du auf jemanden wartest, oder?“", "Du: „Nie wieder.“", "Mia: „Dann ist es gut. Tschüss.“"})
        set Stand = kapitel.Ende
        Weg(MiaSitzt)
        Blende(1.0, 3.0)
        AlleHin()
        Rede(array{"An diesem Morgen finden Bergleute unter Schacht 13 einen verschütteten Zug.", "Dreizehn Reihen. Alle Plätze sind leer.", "Im letzten Wagen sitzt ein Plüschhase. Jemand hat ihm den Mund wieder aufgetrennt."})
        Titel("GEHEIMES ENDE: ENDSTATION")
        Sleep(6.0)
        Schluss()

    Schluss()<suspends>:void =
        Aufgabe("")
        Titel("")
        Rufe("Erwischt: {Gefangen} Mal. Aufzeichnungen: {Seiten} / 5. Es gibt drei Enden.", 7.0)
        Sleep(7.0)
        if (Einer := Alle()[0]):
            RundenEnde.Activate(Einer)

    # ---------------------------------------------------------------- Knoepfe
    KnopfAn(Nummer:int):void =
        if (Knopf := Knoepfe[Nummer]):
            Knopf.Enable()

    KnopfAus(Nummer:int):void =
        if (Knopf := Knoepfe[Nummer]):
            Knopf.Disable()

    KnopfGedrueckt(Agent:agent, Nummer:int):void =
        if (Nummer <= 2):
            SpurFund(Nummer)
        else if (Nummer <= 5):
            SicherungFund(Nummer - 3)
        else if (Nummer = 6):
            set ListeGelesen = true
            Fund(6, array{"Die Passagierliste von heute. Flug 1313, Reihe 13.", "Sitz B: du. Sitz A: nicht besetzt."})
        else if (Nummer = 7):
            KastenPruefen()
        else if (Nummer <= 9):
            Entscheide(Nummer - 7)
        else if (Nummer <= 11):
            set Kanister += 1
            Fund(Nummer, array{"Ein Kanister. Halb voll."})
            Aufgabe("Finde Benzinkanister: {Kanister} / 2, dann starte den Generator im Schuppen")
        else if (Nummer = 12):
            GeneratorStarten()
        else if (Nummer = 13):
            KnopfAus(13)
            set FunkBenutzt = true
        else if (Nummer <= 16):
            Tagebuch(Nummer)
        else if (Nummer = 17):
            set HatSchluessel = true
            Fund(17, array{"Ein alter Schlüssel. Am Anhänger steht: „Schacht 13“.", "Daneben ein Foto. Der Förster und sein Bruder. Das Gesicht des Bruders ist herausgekratzt."})
        else if (Nummer <= 20):
            ZifferFund(Nummer - 18)
        else if (Nummer = 21):
            set Seiten += 1
            Fund(21, array{"Ein Dienstbuch. „Grubenbahn, Schaffner: K. Vahl.“", "Letzter Eintrag, 13. November 1913: „Ein Kind steht noch auf dem Bahnsteig. Ich steige kurz aus und hole es.“"})
        else if (Nummer <= 24):
            RadDrehen(Nummer - 22)
        else if (Nummer = 25):
            set Seiten += 1
            Fund(25, array{"Eine Akte. „Unglück in Schacht 13. 52 Tote. Der Zug wurde nie gefunden.“", "„Einziger Überlebender: Schaffner Konrad Vahl. Er ging jede Nacht zurück, um sie zu suchen.“", "„Eines Nachts kam er nicht mehr hoch.“"})
        else if (Nummer <= 28):
            VentilAuf(Nummer)
        else if (Nummer = 29):
            AufzugPruefen()
        else if (Nummer = 30):
            set KofferOffen = true
            Fund(30, array{"Mias Koffer. Ihr Name steht drauf, in krakeliger Schrift.", "Obendrauf liegt ein Brief: „Für dich, falls du wieder zu spät kommst. Ich hab dir den Fensterplatz freigehalten.“"})
        else if (Nummer <= 32):
            SpurFund(Nummer - 28)
        else if (Nummer = 33):
            Entscheide(3)
        else if (Nummer = 34):
            KnopfAus(34)
            set GitterOffen = true
        else if (Nummer <= 37):
            TresorDrehen(Nummer - 35)
        else if (Nummer <= 41):
            KlotzDruecken(Nummer - 38)
        else if (Nummer <= 44):
            FlughafenComputer(Nummer)
        else if (Nummer = 45):
            KlingelDruck()
        else if (Nummer <= 48):
            ArchivComputer(Nummer)
        else:
            ZettelLesen(Agent, Nummer)

    # ---------------------------------------------------------------- Escape-Rooms
    # Forsthaus: Fenster, Betten und Stuehle im Haus zaehlen = 6, 1, 2
    TresorDrehen(Nummer:int):void =
        if (Alt := TresorWerte[Nummer], Neu := Mod[Alt + 1, 10], Knopf := Knoepfe[Nummer + 35]):
            if (set TresorWerte[Nummer] = Neu) {}
            Knopf.SetInteractionText(R13Text("Tresor, Ziffer {Nummer + 1}: {Neu}"))
            SpielTon(TonKlopfen)
            if (TresorWerte[0] = 6, TresorWerte[1] = 1, TresorWerte[2] = 2, not TresorOffen?):
                set TresorOffen = true
                KnopfAus(35)
                KnopfAus(36)
                KnopfAus(37)
                KnopfAn(17)
                SpielTon(TonMetall)
                Rufe("Klick. Der Tresor ist offen.", 3.0)
                Aufgabe("Nimm den Schlüssel aus dem Tresor")

    # Kinderzimmer: Sonne, Meer, Gras = Gelb, Blau, Gruen
    KlotzDruecken(Farbe:int):void =
        if (not ZimmerGeloest?):
            SpielTon(TonKlopfen)
            if (Farbe = KlotzSchritt + 1):
                set KlotzSchritt += 1
                Rufe("Der Klotz leuchtet kurz auf. {KlotzSchritt} von 3.", 2.0)
                if (KlotzSchritt >= 3):
                    set ZimmerGeloest = true
                    KnopfAn(18)
                    for (Nummer := 38..41):
                        KnopfAus(Nummer)
                    SpielTon(TonFund)
                    Rufe("Eine Zeichnung an der Wand bewegt sich.", 3.0)
            else:
                set KlotzSchritt = 0
                Rufe("Ein Kind kichert: „Falsch! Noch mal von vorn.“", 2.5)

    # Die Tuer faellt zu, sobald jemand im Kinderzimmer steht. Nach 2 Minuten geht sie von selbst auf.
    ZimmerFalle()<suspends>:void =
        Mitte:vector3 = Ort(6, 5.2, 4.2, 0.0)
        WarteAufSpieler(Mitte, 1.6)
        if (not ZimmerGeloest?):
            SpielTon(TonMetall)
            Stelle(Zimmertuer, Ort(6, 5.25, 1.3, 0.01), 90.0)
            Rufe("Die Tür fällt zu! Mia: „Erst spielst du mit mir.“", 4.0)
            race:
                Sleep(120.0)
                loop:
                    if (ZimmerGeloest? or not JemandBei(Mitte, 4.2)?):
                        break
                    Sleep(0.3)
            SpielTon(TonKnarren)
        Weg(Zimmertuer)

    # Wartehalle: Auf welchem Platz sitzt Mia?
    FlughafenComputer(Nummer:int):void =
        if (Nummer = 42):
            KnopfAus(42)
            KnopfAus(43)
            KnopfAus(44)
            KnopfAn(19)
            SpielTon(TonGong)
            Rufe("Bildschirm: „Passagierin gefunden.“ Das Telefon klingelt.", 4.0)
        else:
            SpielTon(TonFunk)
            if (Nummer = 43):
                Rufe("Bildschirm: „13B. Dieser Platz ist noch FREI. Möchten Sie einsteigen?“", 4.0)
            else:
                Rufe("Bildschirm: „Platz 12C. Verstorben 1988.“", 3.0)

    # Geburtstag: so oft klingeln, wie Kerzen auf dem Kuchen stehen = 7
    KlingelDruck():void =
        set Klingeln += 1
        SpielTon(TonGong)
        spawn{KlingelPruefen(Klingeln)}

    KlingelPruefen(Bisher:int)<suspends>:void =
        Sleep(3.5)
        # Nur pruefen, wenn seitdem niemand mehr gedrueckt hat
        if (Bisher = Klingeln):
            if (Bisher = 7):
                KnopfAus(45)
                KnopfAn(20)
                SpielTon(TonFund)
                Rufe("Alle Kerzen gehen aus. Der Kassettenrekorder springt an.", 4.0)
            else:
                set Klingeln = 0
                SpielTon(TonFluestern)
                Rufe("Kinderstimmen: „Falsch gezählt.“", 3.0)

    # Archiv: In welchem Jahr war das Unglueck? Steht im Dienstbuch.
    ArchivComputer(Nummer:int):void =
        if (Nummer = 46):
            KnopfAus(46)
            KnopfAus(47)
            KnopfAus(48)
            KnopfAn(25)
            SpielTon(TonFund)
            Rufe("Bildschirm: „1913. Eine Akte gefunden. Sie liegt im Fach.“", 4.0)
        else:
            SpielTon(TonFunk)
            Rufe("Bildschirm: „Keine Einträge. Lies das Dienstbuch im Schlafsaal.“", 3.5)

    # Zettel sieht nur, wer ihn liest. Man kann ihn beliebig oft lesen.
    ZettelLesen(Agent:agent, Nummer:int):void =
        Texte:[]string = array:
            "FORSTAMT\n\nWer Stimmen aus dem Stollen hört:\nNICHT antworten.\nZum Forsthaus kommen. Licht aus lassen."
            "Damit ich den Code nicht vergesse:\n\nErst die Fenster im Haus.\nDann die Betten.\nDann die Stühle.\n\nImmer schön zählen!"
            "E-MAIL AN DIE ZENTRALE, NICHT GESENDET\n\nEs läuft nachts ums Haus. Drinnen tut es nichts.\nDrei Aufzeichnungen habe ich hier versteckt.\nZwei liegen unten. Wer alle fünf kennt,\nkann es beim NAMEN rufen."
            "Regel der Bergleute:\n\nWenn das Licht flackert, bleib stehen.\nWenn es ausgeht, zähl bis drei.\nWenn du eine Pfeife hörst, ist es zu spät."
            "Mias Regel fürs Aufräumen:\n\nErst die Sonne,\ndann das Meer,\ndann das Gras.\n\nRot ist böse!"
            "AN DAS PERSONAL\n\nDas Kind im gelben Mantel wartet immer noch.\nBitte im Computer ihren Platz suchen.\nEr steht auf der Bordkarte."
            "Einladung!\n\nKlingel genau so oft,\nwie Kerzen auf meinem Kuchen sind.\nDann darfst du reinkommen."
            "ARCHIV\n\nGesucht wird nach JAHR.\nDas Jahr steht im letzten Eintrag\nim Dienstbuch des Schaffners."
            "PATIENTENAKTE 13B\n\nPatient sagt, er sei nie eingestiegen.\nPatient sagt, er höre seine Schwester.\nPatient liegt seit einem Jahr hier.\n\nPatient bist DU."
            "An alle, die hier landen:\n\nEs geht immer die gleiche Runde.\nWarte, bis es vorbei ist, dann lauf.\nDer rote Koffer steht ganz hinten in der Ecke."
            "WARTUNG SCHACHT 13\n\nVentil 1: vorne links, ganz am Rand.\nVentil 2: in der Mitte, rechts am Rand.\nVentil 3: hinten links.\nVentile sind LAUT. Danach sofort weg!"
        if (Inhalt := Texte[Nummer - 49], Spieler := player[Agent], Hud := HudVon[Spieler]):
            Hud.Zettel(Inhalt, 9.0)
            TonFund.Play(Spieler)

    Entscheide(Was:int):void =
        if (Wahl = 0):
            set Wahl = Was

    # Etwas gefunden: Knopf aus, Ton, Text.
    Fund(Nummer:int, Zeilen:[]string):void =
        KnopfAus(Nummer)
        SpielTon(TonFund)
        spawn{Rede(Zeilen)}

    KastenPruefen():void =
        if (Sicherungen < 3):
            Rufe("Es fehlen noch {3 - Sicherungen} Sicherungen.", 3.0)
        else if (not KofferOffen?):
            Rufe("Ich gehe nicht ohne Mias Koffer. Er muss in einer Ecke stehen.", 3.5)
        else:
            KnopfAus(7)
            set TorOffen = true

    GeneratorStarten():void =
        if (Kanister >= 2):
            KnopfAus(12)
            SpielTon(TonMetall)
            set GeneratorAn = true
        else:
            Rufe("Der Tank ist leer. Es fehlen noch {2 - Kanister} Kanister.", 3.0)

    AufzugPruefen():void =
        if (Ventile >= 3):
            KnopfAus(29)
            set AufzugAn = true
        else:
            Rufe("Kein Druck. Es fehlen noch {3 - Ventile} Ventile.", 3.0)

    VentilAuf(Nummer:int):void =
        KnopfAus(Nummer)
        set Ventile += 1
        SpielTon(TonMetall)
        if (Ventile >= 3):
            Aufgabe("Lauf zum Aufzug!")
            Rufe("Der Dampf zischt. Irgendwo rattert der Aufzug.", 3.5)
        else:
            Aufgabe("Öffne 3 Ventile, damit der Aufzug Druck bekommt: {Ventile} / 3")
            Rufe("Das war laut. Es hat dich gehört.", 3.0)
        spawn{Flackern(LichtSchacht, 3)}

    Tagebuch(Nummer:int):void =
        set Seiten += 1
        if (Nummer = 14):
            Fund(14, array{"Tagebuch des Försters, 2. Oktober: „Heute wieder Stimmen aus dem Stollen.“", "„Diesmal klang es wie mein Bruder. Mein Bruder ist seit neun Jahren tot.“"})
        else if (Nummer = 15):
            Fund(15, array{"20. Oktober: „Es hat keine eigene Stimme. Es leiht sich eine.“", "„Immer die von jemandem, den du vermisst. Und es fragt immer nach einer Fahrkarte.“"})
        else:
            Fund(16, array{"13. November: „In den alten Akten steht, wer er war. Wenn man seinen Namen kennt, hört er zu.“", "„Ich gehe heute Nacht hinunter. Mein Bruder wartet.“ Danach kommt keine Seite mehr."})

    ZifferFund(Nummer:int):void =
        if (Ziffer := Ziffern[Nummer]):
            set ZiffernGefunden += 1
            Aufgabe("Finde 3 Ziffern für die Stahltür: {ZiffernGefunden} / 3")
            if (Nummer = 0):
                Fund(18, array{"Das ist Mias Zimmer. Genau so sah es aus. Bis hin zu den Bauklötzen.", "Eine Zeichnung: zwei Strichmännchen vor einem Flugzeug. Eins ist durchgestrichen.", "In der Ecke steht: „Erstes Rad: {Ziffer}“"})
            else if (Nummer = 1):
                Fund(19, array{"Der Flughafen. Ihr Gate. Hier hat sie auf mich gewartet.", "Telefon, Mias Stimme: „Hallo? Ich bin's. Die Frau sagt, ich muss jetzt einsteigen. Wo bist du?“", "Das Band knackt. Eine andere Stimme: „Zweites Rad: {Ziffer}“"})
            else:
                Fund(20, array{"Ihr Geburtstag. Der Kuchen ist noch frisch. Die Kerzen brennen.", "Kassette, viele Kinder singen. Dann hören alle gleichzeitig auf.", "Mia, auf dem Band: „Drittes Rad: {Ziffer}. Und jetzt puste die Kerzen aus.“"})
            spawn{KammerSchreck(ZiffernGefunden)}

    # Nach jeder Ziffer veraendert sich der Gang.
    KammerSchreck(Mal:int)<suspends>:void =
        Sleep(9.0)
        if (Mal = 1):
            Klopfen()
        else if (Mal = 2, not SchreckLaeuft?):
            set SchreckLaeuft = true
            Flackern(LichtKammern, 2)
            Stelle(MiaSteht, Ort(6, 25.6, 0.0, 0.56), 180.0)
            SpielTon(TonFluestern)
            Rufe("Mia steht am Ende des Gangs.", 3.0)
            Sleep(4.0)
            Licht(LichtKammern, false)
            Weg(MiaSteht)
            Sleep(1.0)
            Licht(LichtKammern, true)
            set SchreckLaeuft = false
        else if (Mal = 3):
            Pfeife()

    RadDrehen(Nummer:int):void =
        if (Alt := RadWerte[Nummer], Neu := Mod[Alt + 1, 10], Knopf := Knoepfe[Nummer + 22]):
            if (set RadWerte[Nummer] = Neu) {}
            Knopf.SetInteractionText(R13Text("Rad {Nummer + 1} drehen: {Neu}"))
            SpielTon(TonKlopfen)
            if (RadWerte[0] = Ziffern[0], RadWerte[1] = Ziffern[1], RadWerte[2] = Ziffern[2]):
                KnopfAus(22)
                KnopfAus(23)
                KnopfAus(24)
                set CodeRichtig = true

    SpurFund(Nummer:int):void =
        if (Schon := SpurGefunden[Nummer], not Schon?):
            if (set SpurGefunden[Nummer] = true) {}
            set Spuren += 1
            Aufgabe("Finde Mias Spuren: {Spuren} / 5")
            if (Nummer = 0):
                Fund(0, array{"Ein Stück von ihrer Regenjacke. Trocken. Dabei regnet es seit Stunden."})
            else if (Nummer = 1):
                Fund(1, array{"Mias Bordkarte, Sitz 13A. Das Datum ist vom letzten Jahr.", "Und in der Mitte ist ein Loch. Wie von einer alten Lochzange."})
            else if (Nummer = 2):
                Fund(2, array{"Herr Löffel. Jemand hat ihm den Mund zugenäht.", "Damit er nichts verrät."})
            else if (Nummer = 3):
                Fund(31, array{"Ein Handy. Mein Handy. 13 verpasste Anrufe von Mia.", "Alle vom selben Morgen. Alle von letztem Jahr."})
            else:
                Fund(32, array{"Der Flugschreiber läuft noch.", "Pilot: „Da steht einer im Gang. Der gehört nicht zur Crew.“", "Pilot: „Er locht die Bordkarten.“ Dann nur noch Rauschen."})
            if (Spuren = 2 or Spuren = 4):
                spawn{GestaltImWald()}

    SicherungFund(Nummer:int):void =
        if (Schon := SicherungWeg[Nummer], not Schon?):
            if (set SicherungWeg[Nummer] = true) {}
            set Sicherungen += 1
            KnopfAus(Nummer + 3)
            SpielTon(TonFund)
            Aufgabe("Finde Mias Koffer und 3 Sicherungen: {Sicherungen} / 3")
            spawn{Flackern(LichtHalle, 2)}
