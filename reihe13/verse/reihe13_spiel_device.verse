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

kapitel := enum{Flugzeug, Wald, Stollen, Halle, Hoehle, Ende}

# Meldet, welcher Knopf gedrueckt wurde.
knopf_lauscher := class:
    Spiel:reihe13_spiel_device
    Nummer:int

    BeiDruck(Agent:agent):void =
        Spiel.KnopfGedrueckt(Agent, Nummer)

reihe13_spiel_device := class(creative_device):

    # --- Knoepfe (Reihenfolge: siehe Anleitung) ----------------------------
    # 0 Jacke, 1 Bordkarte, 2 Hase, 3-5 Sicherungen, 6 Passagierliste, 7 Sicherungskasten, 8 Loslassen, 9 Mitnehmen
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

    # --- Zahlen zum Einstellen ---------------------------------------------------
    @editable
    SchreckPauseKurz:float = 45.0
    @editable
    SchreckPauseLang:float = 85.0
    @editable
    WesenTempo:float = 230.0
    @editable
    FangAbstand:float = 170.0
    # Testmodus: kurzer Flug, Schrecken alle 10 Sekunden
    @editable
    Testmodus:logic = false

    var HudVon:[player]reihe13_hud = map{}
    var Stand:kapitel = kapitel.Flugzeug
    var Spuren:int = 0
    var SpurGefunden:[]logic = array{false, false, false}
    var Sicherungen:int = 0
    var SicherungWeg:[]logic = array{false, false, false}
    var ListeGelesen:logic = false
    var TorOffen:logic = false
    var Wahl:int = 0
    var LetzterSchrei:int = -1
    var LetzterSchreck:int = -1
    var SchreckLaeuft:logic = false
    var Gefangen:int = 0

    # Meter im Ort -> Punkt in der Welt. Die fuenf Orte liegen je 100 m auseinander.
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
        if (Knoepfe.Length <> 10):
            Print("REIHE 13: Knoepfe braucht genau 10 Eintraege, gefunden: {Knoepfe.Length}")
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
        KapitelStollen()
        KapitelHalle()
        KapitelHoehle()

    KnopfTexte():void =
        Texte:[]string = array{"Gelber Stofffetzen", "Bordkarte 13A", "Herr Löffel", "Sicherung nehmen", "Sicherung nehmen", "Sicherung nehmen", "Passagierliste lesen", "Sicherungen einsetzen", "Hasen zurückgeben und loslassen", "Mia mit nach Hause nehmen"}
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
        case (Stand):
            kapitel.Flugzeug => Ort(0, Platz * 1.4 - 2.1, -12.0, 1.0)
            kapitel.Wald => Ort(1, -5.0 + Platz * 0.5, -2.5 + Seite, 1.6)
            kapitel.Stollen => Ort(2, 0.9 + Platz * 0.7, 0.3, 1.1)
            kapitel.Halle => Ort(3, 1.0, Seite, 1.0)
            kapitel.Hoehle => Ort(4, -8.4, Seite, 1.6)
            kapitel.Ende => Ort(0, Platz * 1.4 - 2.1, -12.0, 1.0)

    BringeHin(Spieler:player, Platz:int):void =
        if (Figur := Spieler.GetFortCharacter[]):
            if (Figur.TeleportTo[Startpunkt(Platz), Drehung(0.0)]) {}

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
        Flackern(LichtHalle, 3)
        SpielTon(TonHerz)

    # Verteilt ueber das ganze Spiel Schrecken, nie zweimal dieselbe Art hintereinander.
    SchreckRegie()<suspends>:void =
        loop:
            Pause:float = if (Testmodus?) then 10.0 else GetRandomFloat(SchreckPauseKurz, SchreckPauseLang)
            Sleep(Pause)
            if (Stand = kapitel.Hoehle or Stand = kapitel.Ende):
                break
            Spieler:[]player = Alle()
            if (Spieler.Length > 0, Opfer := Spieler[GetRandomInt(0, Spieler.Length - 1)]):
                var Art:int = GetRandomInt(0, 2)
                if (Art = LetzterSchreck, Anders := Mod[Art + 1, 3]):
                    set Art = Anders
                set LetzterSchreck = Art
                if (Art = 0):
                    GesichtSchreck(Opfer, 0.7)
                else if (Art = 1):
                    HinterDir(Opfer)
                else:
                    Lichtaussetzer()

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
                        Hud.Untertitel("Der Nebel führt dich zurück zum Wrack.", 3.0)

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
            Sage("Nachtflug 1313. Nur noch vierzig Minuten bis nach Hause.", 4.0)
            Sage("Mia: „Bist du noch wach?“", 3.0)
            Sage("Mia: „Herr Löffel hat Angst. Er sagt, da draußen fliegt jemand mit.“", 4.5)
            Sage("Mia: „Er sagt, Reihe 13 kommt nie an.“", 4.0)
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
        KnopfAn(0)
        KnopfAn(1)
        KnopfAn(2)
        Aufgabe("Finde Mias Spuren: 0 / 3")
        Blende(0.0, 2.5)
        Sage("Mein Kopf ... Mia? Mia!", 3.0)
        Sage("Ihr Platz ist leer. Der Gurt ist noch zu.", 3.5)
        loop:
            if (Spuren >= 3):
                break
            Sleep(0.3)
        Aufgabe("Folge der Stimme zum Stollen")
        SpielTon(TonFluestern)
        Rufe("Mia, weit weg: „Hier unten ist es warm ...“", 4.0)
        # Mia steht im Eingang und verschwindet, sobald man nah genug ist
        loop:
            if (not SchreckLaeuft?):
                break
            Sleep(0.1)
        set SchreckLaeuft = true
        Stelle(MiaSteht, Ort(1, 21.5, 0.4, 0.45), 180.0)
        WarteAufSpieler(Ort(1, 21.5, 0.4, 0.5), 7.0)
        Weg(MiaSteht)
        set SchreckLaeuft = false
        SpielTon(TonFluestern)
        WarteAufSpieler(Ort(1, 23.0, 0.4, 0.5), 2.6)
        Blende(1.0, 1.0)
        Weg(Hase)

    # Gestalt zwischen den Baeumen, nur kurz zu sehen.
    GestaltImWald()<suspends>:void =
        Stelle(WesenSteht, Ort(1, 16.5, 5.2, -0.12), 227.0)
        SpielTon(TonKnarren)
        Sleep(1.6)
        Weg(WesenSteht)
        SpielTon(TonHerz)

    # ---------------------------------------------------------------- Kapitel 3: Stollen
    KapitelStollen()<suspends>:void =
        set Stand = kapitel.Stollen
        AlleHin()
        Licht(LichtStollen, true)
        Aufgabe("Geh tiefer in den Stollen")
        Blende(0.0, 1.5)
        Sage("Wer hat das hier gegraben? An den Balken steht überall dieselbe Zahl. 13.", 4.5)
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
        Rufe("Es ist weg.", 2.5)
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

    # ---------------------------------------------------------------- Kapitel 4: Kofferhalle
    KapitelHalle()<suspends>:void =
        set Stand = kapitel.Halle
        AlleHin()
        Licht(LichtHalle, true)
        KnopfAn(3)
        KnopfAn(4)
        KnopfAn(5)
        KnopfAn(6)
        KnopfAn(7)
        Aufgabe("Finde 3 Sicherungen für das Tor: 0 / 3")
        Blende(0.0, 1.5)
        Sage("Koffer. Hunderte. Jeder von einem anderen Flug.", 3.5)
        Rufe("Es sucht dich. Bleib von ihm weg!", 3.5)
        race:
            WesenStreift()
            WesenFaengt()
            loop:
                if (TorOffen?):
                    break
                Sleep(0.3)
        Weg(WesenSteht)
        SpielTon(TonKnarren)
        Tor:vector3 = HallenTor.GetTransform().Translation
        TorBlick:rotation = HallenTor.GetTransform().Rotation
        HallenTor.MoveTo(Tor + vector3{X := 0.0, Y := 0.0, Z := 260.0}, TorBlick, 2.5)
        Aufgabe("Geh durch das Tor")
        WarteAufSpieler(Ort(3, 25.4, 0.0, 0.0), 1.8)
        Blende(1.0, 1.0)

    # Runde durch die drei Gaenge zwischen den Regalen.
    WesenStreift()<suspends>:void =
        WegX:[]float = array{25.0, 25.0, 13.0, 1.4, 1.4, 13.0, 25.0, 25.0, 13.0, 1.4, 1.4, 13.0}
        WegY:[]float = array{0.0, 4.4, 4.4, 4.4, 0.0, 0.0, 0.0, -4.4, -4.4, -4.4, 0.0, 0.0}
        Stelle(WesenSteht, Ort(3, 25.0, 0.0, 0.0), 180.0)
        Sleep(6.0)
        loop:
            for (Nummer -> X : WegX, Y := WegY[Nummer]):
                Von:vector3 = WesenSteht.GetTransform().Translation
                Nach:vector3 = Ort(3, X, Y, 0.0)
                Strecke:float = DistanceXY(Von, Nach)
                if (Strecke > 20.0):
                    Richtung:vector3 = Nach - Von
                    Gier:float = RadiansToDegrees(ArcTan(Richtung.Y, Richtung.X))
                    Schau:rotation = MakeRotationFromYawPitchRollDegrees(Gier, 0.0, 0.0)
                    WesenSteht.MoveTo(Von, Schau, 0.4)
                    WesenSteht.MoveTo(Nach, Schau, Strecke / Max(WesenTempo, 50.0))
                if (GetRandomInt(0, 3) = 0):
                    SpielTon(TonKnarren)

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

    # ---------------------------------------------------------------- Kapitel 5: Hoehle
    KapitelHoehle()<suspends>:void =
        set Stand = kapitel.Hoehle
        AlleHin()
        Stelle(MiaSitzt, Ort(4, -0.02, 0.48, 1.63), 0.0)
        Aufgabe("Geh zu Mia")
        Blende(0.0, 3.0)
        Sage("Sitze. Von jedem Flug, der nie angekommen ist.", 4.0)
        WarteAufSpieler(Ort(4, 0.0, 0.0, 1.0), 4.5)
        Sage("Mia: „Du hast mich gefunden.“", 3.0)
        if (ListeGelesen?):
            Sage("Die Liste. Auf 13A saß heute niemand.", 3.5)
        Sage("Mia: „Ich bin vor einem Jahr geflogen. Allein. Du kamst zu spät zum Flughafen.“", 5.0)
        Sage("Mia: „Es hat meine Stimme genommen, damit du zu ihm kommst.“", 4.5)
        Sage("Mia: „Nimmst du mich mit? Oder lässt du mich los?“", 4.0)
        Aufgabe("Entscheide dich")
        KnopfAn(8)
        KnopfAn(9)
        loop:
            if (Wahl > 0):
                break
            Sleep(0.2)
        KnopfAus(8)
        KnopfAus(9)
        if (Wahl = 1):
            EndeLoslassen()
        else:
            EndeMitnehmen()

    EndeLoslassen()<suspends>:void =
        set Stand = kapitel.Ende
        Stelle(Hase, Ort(4, 0.20, 0.45, 1.75), 0.0)
        Sage("Du legst ihr Herrn Löffel in den Schoß.", 3.5)
        Sage("Mia: „Danke. Jetzt hat er keine Angst mehr.“", 4.0)
        Weg(MiaSitzt)
        Blende(1.0, 2.5)
        Titel("ENDE: LOSGELASSEN")
        Sage("Die Retter finden dich im Morgengrauen. In deiner Hand: eine Bordkarte. Sitz 13B.", 6.0)
        Schluss()

    EndeMitnehmen()<suspends>:void =
        set Stand = kapitel.Ende
        Sage("Du nimmst ihre Hand. Sie ist eiskalt.", 3.0)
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
        Sage("Nachtflug 1313. Nur noch vierzig Minuten bis nach Hause.", 4.0)
        Sage("Mia: „Bist du noch wach?“", 3.0)
        Weg(MiaSitzt)
        Stelle(MiaStarrt, Ort(0, -0.10, 1.47, 0.51), 0.0)
        Schrei()
        Sleep(0.8)
        Blende(1.0, 0.1)
        Titel("ENDE: REIHE 13 KOMMT NIE AN")
        Sleep(5.0)
        for (Spieler : Alle()):
            FlugKamera.RemoveFrom(Spieler)
        Festhalten(false)
        Schluss()

    Schluss()<suspends>:void =
        Aufgabe("")
        Sage("Es hat dich {Gefangen} Mal erwischt. Es gibt noch ein anderes Ende.", 6.0)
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
            KnopfAus(6)
            SpielTon(TonFund)
            Rufe("Flug 1313, Reihe 13. Sitz B: du. Sitz A: nicht besetzt.", 5.0)
        else if (Nummer = 7):
            if (Sicherungen >= 3):
                KnopfAus(7)
                set TorOffen = true
            else:
                Rufe("Es fehlen noch {3 - Sicherungen} Sicherungen.", 3.0)
        else if (Wahl = 0):
            set Wahl = Nummer - 7

    SpurFund(Nummer:int):void =
        if (Schon := SpurGefunden[Nummer], not Schon?):
            if (set SpurGefunden[Nummer] = true) {}
            set Spuren += 1
            KnopfAus(Nummer)
            SpielTon(TonFund)
            Aufgabe("Finde Mias Spuren: {Spuren} / 3")
            if (Nummer = 0):
                Rufe("Ein Stück von ihrer Regenjacke. Trocken. Dabei regnet es seit Stunden.", 4.5)
            else if (Nummer = 1):
                Rufe("Mias Bordkarte, Sitz 13A. Das Datum ist vom letzten Jahr.", 4.5)
            else:
                Rufe("Herr Löffel. Jemand hat ihm den Mund zugenäht.", 4.5)
            if (Spuren = 2):
                spawn{GestaltImWald()}

    SicherungFund(Nummer:int):void =
        if (Schon := SicherungWeg[Nummer], not Schon?):
            if (set SicherungWeg[Nummer] = true) {}
            set Sicherungen += 1
            KnopfAus(Nummer + 3)
            SpielTon(TonFund)
            Aufgabe("Finde 3 Sicherungen für das Tor: {Sicherungen} / 3")
            spawn{Flackern(LichtHalle, 2)}
