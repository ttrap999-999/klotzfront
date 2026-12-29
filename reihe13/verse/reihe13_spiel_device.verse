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
            Print("ROW 13: Knoepfe needs exactly 60 entries, found: {Knoepfe.Length}")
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
            "Yellow piece of cloth"
            "Boarding pass 13A"
            "Mr. Spoon"
            "Take fuse"
            "Take fuse"
            "Take fuse"
            "Read passenger list"
            "Insert fuses"
            "Give back the rabbit and let go"
            "Take Mia home"
            "Take fuel can"
            "Take fuel can"
            "Start generator"
            "Use radio"
            "Read diary"
            "Read diary"
            "Read diary"
            "Take key"
            "Look at drawing"
            "Pick up phone"
            "Play tape"
            "Read service log"
            "Turn wheel 1: 0"
            "Turn wheel 2: 0"
            "Turn wheel 3: 0"
            "Read file"
            "Open valve"
            "Open valve"
            "Open valve"
            "Call elevator"
            "Open Mia's suitcase"
            "Pick up phone"
            "Play flight recorder"
            "Call the name"
            "Unlock gate"
            "Safe, digit 1: 0"
            "Safe, digit 2: 0"
            "Safe, digit 3: 0"
            "Red block"
            "Yellow block"
            "Blue block"
            "Green block"
            "Enter: seat 13A"
            "Enter: seat 13B"
            "Enter: seat 12C"
            "Ring the bell"
            "Enter: 1913"
            "Enter: 1931"
            "Enter: 1954"
            "Read note"
            "Read note"
            "Use laptop"
            "Read note"
            "Read note"
            "Read note"
            "Read note"
            "Read note"
            "Use laptop"
            "Read note"
            "Read note"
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
                    Hud.Untertitel("“Behind you.”", 2.5)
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
        Rufe("Knock. Knock. Knock.", 2.5)
        Sleep(3.0)

    # Die Trillerpfeife des Schaffners.
    Pfeife()<suspends>:void =
        SpielTon(TonPfeife)
        Rufe("Somewhere in the dark: “Tickets, please.”", 3.0)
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
                        Hud.Untertitel("The fog leads you back.", 3.0)
                else if (Stand = kapitel.Huette, DistanceXY(Punkt, Ort(5, 4.0, 0.0, 0.0)) > 2400.0):
                    BringeHin(Spieler, Platz)
                    if (Hud := HudVon[Spieler]):
                        Hud.Untertitel("The fog leads you back.", 3.0)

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
        Titel("ROW 13")
        Rufe("Warning: horror with loud jump scares and flickering lights.", 4.0)
        Sleep(4.0)
        Titel("")
        Blende(0.0, 2.0)
        if (not Testmodus?):
            SpielTon(TonGong)
            Rede(array{"Night flight 1313. Only forty more minutes until we're home.", "Mia: “Are you still awake?”", "You: “I am now.”", "Mia: “Remember last year? You said you would fly with me.”", "You: “But I'm right here, Mia.”", "Mia: “Yes. Now you are.”"})
            SpielTon(TonKnarren)
            Flackern(LichtFlugzeug, 2)
            Rede(array{"Mia: “Mr. Spoon is scared. He says someone is flying with us, out there.”", "Announcement: “We are passing through light turbulence. Please keep your seat belts fastened.”", "Mia: “That was not the pilot.”", "You: “Then who was it?”", "Mia: “The man who wants the tickets.”", "Mia: “He is counting the rows. Ten. Eleven. Twelve.”", "Mia: “He says row 13 never arrives.”"})
        SpielTon(TonKnarren)
        Flackern(LichtFlugzeug, 4)
        Licht(LichtFlugzeug, false)
        Sage("...", 1.6)
        # Schreck 1: Licht weg, Feuer am Fenster, Mia starrt dich an
        Weg(MiaSitzt)
        Stelle(MiaStarrt, Ort(0, -0.10, 1.47, 0.51), 0.0)
        Licht(LichtFeuerFenster, true)
        Schrei()
        Rufe("Mia: “You promised you would never let me go.”", 3.5)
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
        Aufgabe("Find Mia's traces: 0 / 5")
        Blende(0.0, 2.5)
        Rede(array{"My head ... Mia? Mia!", "Her seat is empty. The belt is still buckled.", "Nobody is here. No passengers. No crew. Only suitcases.", "I have to find her. Maybe she left some traces."})
        loop:
            if (Spuren >= 5, not Redet?):
                break
            Sleep(0.3)
        Aufgabe("Follow the voice to the mine tunnel")
        SpielTon(TonFluestern)
        Rede(array{"Mia, far away: “It's warm down here ...”"})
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
        Rede(array{"Mia! Wait!", "The gate is locked. There is no way she went through there.", "A note on the gate: “No entry. The ranger has the key.”", "There was a signpost behind the wreck."})
        Aufgabe("Walk past the wreck to the signpost")
        # Auf dem Rueckweg steht es ploetzlich mitten im Weg
        WarteAufSpieler(Ort(1, 7.0, -2.3, 0.0), 2.5)
        WarteAufRuhe()
        Stelle(WesenSteht, Ort(1, -3.0, -2.0, 0.0), 0.0)
        SpielTon(TonPfeife)
        Rufe("“Tickets, please.”", 2.5)
        Sleep(2.2)
        Weg(WesenSteht)
        SpielTon(TonHerz)
        Rede(array{"What was that? It was wearing a cap. Like a train conductor."})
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
        Aufgabe("Look around the ranger's house")
        Blende(0.0, 2.0)
        Rede(array{"The ranger's house. The door is open.", "Hello? Is anyone there? We had an accident!"})
        WarteAufSpieler(Ort(5, 2.5, 0.0, 0.0), 2.4)
        SpielTon(TonKnarren)
        Rede(array{"The stove is still warm. But nobody has been here for months.", "A radio! But there is no power.", "There is a generator in the shed outside. It needs fuel."})
        if (not GeneratorAn?):
            Aufgabe("Find fuel cans: {Kanister} / 2, then start the generator in the shed")
        loop:
            if (GeneratorAn?, not Redet?):
                break
            Sleep(0.3)
        Licht(LichtHuette, true)
        KnopfAn(13)
        Aufgabe("Use the radio in the house")
        Rede(array{"The lights go on in the house. Someone was just standing at the window."})
        loop:
            if (FunkBenutzt?):
                break
            Sleep(0.2)
        SpielTon(TonFunk)
        Rede(array{"You: “Hello? This is ... we crashed! Flight 1313!”", "Radio: “This is rescue control. Repeat your flight number.”", "You: “1313! My little sister is missing. Her name is Mia.”", "Radio: “That is not funny. Flight 1313 disappeared exactly one year ago.”", "You: “No. I was just in there!”", "Radio: “You were on the list. Seat 13B. But you never boarded.”"})
        Flackern(LichtHuette, 3)
        SpielTon(TonFunk)
        Rede(array{"Radio: “...”", "Mia, on the radio: “Turn off the light. He can see the light.”"})
        # Belagerung: es laeuft um das Haus. Drinnen ist man sicher.
        set ImHaus = true
        Licht(LichtHuette, false)
        Aufgabe("Stay in the house! It is walking around outside")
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
        Aufgabe("Open the safe in the bedroom. The note in the house reveals the code")
        Rede(array{"It's gone. I have to get out of here.", "The ranger must have the key to the gate. There is a safe in the next room."})
        loop:
            if (HatSchluessel?, not Redet?):
                break
            Sleep(0.3)
        Aufgabe("Take the path back to the mine tunnel")
        WarteAufSpieler(Ort(5, -13.0, 0.0, 0.0), 2.4)
        Blende(1.0, 1.0)

    DrinImHaus(Punkt:vector3):logic =
        Ecke:vector3 = Ort(5, 0.0, 3.2, 0.0)
        Gegen:vector3 = Ort(5, 9.0, -3.2, 0.0)
        if (Punkt.X > Ecke.X, Punkt.X < Gegen.X, Punkt.Y > Ecke.Y, Punkt.Y < Gegen.Y) then true else false

    Belagerung()<suspends>:void =
        Sleep(5.0)
        Rufe("From outside: “Tickets, please.”", 3.0)
        Sleep(8.0)
        SpielTon(TonKlopfen)
        Rufe("Something knocks on the wall. Right next to you.", 3.0)
        Sleep(8.0)
        SpielTon(TonFluestern)
        Rufe("Mia, outside: “Open up. I'm cold.”", 3.5)
        Sleep(7.0)
        Rufe("Mia, very quietly in your ear: “That is not me.”", 3.5)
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
        Aufgabe("Unlock the gate at the mine tunnel")
        Blende(0.0, 1.5)
        Rede(array{"The fires are still burning. But the wreck ... it looks so much older.", "Moss on the seats. Rust on the hull. As if it had been here for a year."})
        loop:
            if (GitterOffen?):
                break
            Sleep(0.2)
        SpielTon(TonMetall)
        Offen:transform = Gitter.GetTransform()
        Gitter.MoveTo(Offen.Translation - vector3{X := 0.0, Y := 0.0, Z := 280.0}, Offen.Rotation, 2.0)
        Rede(array{"Mia, deep below: “Hurry up. The train is leaving soon.”"})
        Aufgabe("Enter the mine tunnel")
        WarteAufSpieler(Ort(1, 23.4, 0.4, 0.5), 2.2)
        Blende(1.0, 1.0)

    # ---------------------------------------------------------------- Kapitel 4: Stollen
    KapitelStollen()<suspends>:void =
        set Stand = kapitel.Stollen
        AlleHin()
        Licht(LichtStollen, true)
        KnopfAn(52)
        Aufgabe("Go deeper into the tunnel")
        Blende(0.0, 1.5)
        Rede(array{"Who dug this? The same number is on every beam. 13.", "There are tracks on the ground. A mine train used to run here."})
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
        Rede(array{"It's gone.", "Mia: “Are you counting? At 13 you have to close your eyes.”"})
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
        Aufgabe("Find 3 digits for the steel door: 0 / 3")
        Blende(0.0, 1.5)
        Rede(array{"A hallway. Deep under the ground. And every door says 13.", "There is a steel door with three wheels at the end. I need the code.", "Wait. These rooms ... I know them."})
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
        Rufe("The door opens. Behind you, the lights go out.", 3.0)
        Offen:transform = Stahltuer.GetTransform()
        Stahltuer.MoveTo(Offen.Translation + vector3{X := 0.0, Y := 0.0, Z := 240.0}, Offen.Rotation, 3.0)
        Aufgabe("Go through the steel door")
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
        Rufe("Someone is breathing behind the curtain.", 2.5)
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
        Aufgabe("Find Mia's suitcase and 3 fuses: 0 / 3")
        Blende(0.0, 1.5)
        Rede(array{"Suitcases. Hundreds of them. Each one from a different flight.", "1954. 1971. 1988. He collects them. For more than a hundred years.", "Mia's suitcase must be here too. It is small and red."})
        Rufe("It is looking for you. Stay away from it!", 3.5)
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
        Aufgabe("Go through the gate")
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
                        Hud.Untertitel("You wake up at the entrance. It is playing with you.", 3.5)

    # ---------------------------------------------------------------- Kapitel 7: Schacht 13
    KapitelSchacht()<suspends>:void =
        set Stand = kapitel.Schacht
        AlleHin()
        Licht(LichtSchacht, true)
        for (Nummer := 26..28):
            KnopfAn(Nummer)
        KnopfAn(29)
        KnopfAn(59)
        Aufgabe("Open 3 valves to give the elevator pressure: 0 / 3")
        Blende(0.0, 1.5)
        Rede(array{"Shaft 13. This is where it all began.", "The elevator runs on steam. There are red lamps on the pipes, the valves must be there."})
        Rufe("It is in here with you.", 3.0)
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
        Rufe("The elevator moves. Down. Further and further down.", 4.0)
        Blende(1.0, 2.5)
        Rede(array{"Mia: “Do you know why you can't remember boarding?”", "Mia: “Because you were not there.”"})

    RundeSchacht():[]vector3 =
        array{Ort(7, 22.5, 4.5, 0.0), Ort(7, 19.5, 4.5, 0.0), Ort(7, 19.5, 7.5, 0.0), Ort(7, 13.5, 7.5, 0.0), Ort(7, 13.5, 1.5, 0.0), Ort(7, 10.5, 1.5, 0.0), Ort(7, 10.5, -7.5, 0.0), Ort(7, 7.5, -7.5, 0.0), Ort(7, 7.5, -4.5, 0.0), Ort(7, 4.5, -4.5, 0.0), Ort(7, 4.5, 7.5, 0.0), Ort(7, 19.5, 7.5, 0.0), Ort(7, 19.5, -1.5, 0.0), Ort(7, 13.5, -1.5, 0.0), Ort(7, 19.5, -1.5, 0.0), Ort(7, 19.5, 4.5, 0.0), Ort(7, 22.5, 4.5, 0.0), Ort(7, 22.5, 1.5, 0.0)}

    # ---------------------------------------------------------------- Kapitel 8: Hoehle
    KapitelHoehle()<suspends>:void =
        set Stand = kapitel.Hoehle
        AlleHin()
        Licht(LichtHoehle, true)
        Stelle(MiaSitzt, Ort(4, -0.02, 0.48, 1.63), 0.0)
        Aufgabe("Go to Mia")
        Blende(0.0, 3.0)
        Rede(array{"Seats. From every flight that never arrived."})
        WarteAufSpieler(Ort(4, 0.0, 0.0, 1.0), 4.5)
        Rede(array{"Mia: “You found me.”", "You: “Come on, let's go home.”"})
        HoehlenSchreck()
        Rede(array{"Mia: “Did you see him? He used to be a human.”", "Mia: “He was the conductor of the mine train. 1913. His train never came back up.”", "Mia: “Thirteen rows. Every seat taken. Only his stayed empty, because he had stepped off.”", "Mia: “Ever since, he looks for people who were not there either. Like you.”"})
        if (ListeGelesen?):
            Rede(array{"The list. Nobody was sitting in 13A today."})
        Rede(array{"Mia: “I flew one year ago. Alone. You were late to the airport.”", "You: “I overslept. I only overslept, Mia.”", "Mia: “I know. I was never angry at you.”", "Mia: “He took my voice so you would come to him. He needs someone for 13B.”", "Mia: “Will you take me with you? Or will you let me go?”"})
        Aufgabe("Make your choice")
        KnopfAn(8)
        KnopfAn(9)
        if (Seiten >= 5):
            Rufe("You know his name. You could call it.", 5.0)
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
        Rufe("Very close: “Tickets, please.”", 2.2)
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
        Rede(array{"You put Mr. Spoon in her lap.", "You: “I should have been there.”", "Mia: “But you came. Just a little late.”", "Mia: “Thank you. Now Mr. Spoon is not scared anymore.”"})
        Weg(MiaSitzt)
        Weg(Hase)
        SpielTon(ErsterSchrei())
        Licht(LichtHoehle, false)
        Rede(array{"Mia, from everywhere: “He is angry. Run! Don't look back!”"})
        Blende(1.0, 0.5)
        set Stand = kapitel.Flucht
        Aufgabe("RUN!")
        Licht(LichtKammern, true)
        Licht(LichtStollen, true)
        FluchtStrecke(0, FluchtKammern(), Ort(6, 1.0, 0.0, 0.0))
        FluchtStrecke(1, FluchtStollen(), StollenPunkt(1.4))
        FluchtStrecke(2, FluchtWald(), Ort(1, -8.0, 0.0, 0.0))
        set Stand = kapitel.Ende
        AlleHin()
        Aufgabe("")
        Rede(array{"It is getting light. For the first time tonight.", "The whistle has gone silent.", "The rescuers find you on the road at dawn.", "“How did you get here?” they ask. “There has been nothing here for a year.”", "There is a boarding pass in your hand. Seat 13B. Not punched.", "On the back, in a child's handwriting: “Have a good flight.”"})
        Titel("ENDING 1: LET GO")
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
            Rufe("Mia: “No! Again! Run!”", 2.0)
            Sleep(1.0)
        Aufraeumen()
        Blende(1.0, 0.3)

    FluchtFang()<suspends>:void =
        loop:
            if (JemandBei(WesenSteht.GetTransform().Translation, FangAbstand / 100.0)?):
                break
            Sleep(0.1)

    EndeMitnehmen()<suspends>:void =
        Rede(array{"You take her hand. It is ice cold.", "Mia: “So you are staying.”"})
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
        Rede(array{"Night flight 1313. Only forty more minutes until we're home.", "Mia: “Are you still awake?”", "You: “I am now.”", "Mia: “Ticket, please.”"})
        Weg(MiaSitzt)
        Stelle(MiaStarrt, Ort(0, -0.10, 1.47, 0.51), 0.0)
        Schrei()
        Sleep(0.8)
        Blende(1.0, 0.1)
        Titel("ENDING 2: ROW 13 NEVER ARRIVES")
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
        Rede(array{"You: “Konrad Vahl!”", "It stops. For the first time, it is completely silent.", "You: “Konrad Vahl, conductor of the mine train. You stepped off to get a child who was standing on the platform.”", "You: “You did not abandon anyone. It was not your fault.”", "It takes off its cap.", "The conductor: “Then ... is the train complete now?”", "Mia: “Yes. You may depart.”"})
        SpielTon(TonPfeife)
        Sleep(2.0)
        Weg(WesenSteht)
        Rede(array{"Above you, a seat belt clicks open. Then another one. Then all of them.", "Mia: “And you? You will never fall asleep again when you are waiting for someone, right?”", "You: “Never again.”", "Mia: “Then it's okay. Bye.”"})
        set Stand = kapitel.Ende
        Weg(MiaSitzt)
        Blende(1.0, 3.0)
        AlleHin()
        Rede(array{"That morning, miners find a buried train below shaft 13.", "Thirteen rows. Every seat is empty.", "A stuffed rabbit sits in the last car. Someone has opened its mouth again."})
        Titel("SECRET ENDING: LAST STOP")
        Sleep(6.0)
        Schluss()

    Schluss()<suspends>:void =
        Aufgabe("")
        Titel("")
        Rufe("Caught: {Gefangen} times. Records: {Seiten} / 5. There are three endings.", 7.0)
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
            Fund(6, array{"Today's passenger list. Flight 1313, row 13.", "Seat B: you. Seat A: not taken."})
        else if (Nummer = 7):
            KastenPruefen()
        else if (Nummer <= 9):
            Entscheide(Nummer - 7)
        else if (Nummer <= 11):
            set Kanister += 1
            Fund(Nummer, array{"A fuel can. Half full."})
            Aufgabe("Find fuel cans: {Kanister} / 2, then start the generator in the shed")
        else if (Nummer = 12):
            GeneratorStarten()
        else if (Nummer = 13):
            KnopfAus(13)
            set FunkBenutzt = true
        else if (Nummer <= 16):
            Tagebuch(Nummer)
        else if (Nummer = 17):
            set HatSchluessel = true
            Fund(17, array{"An old key. The tag says: “Shaft 13”.", "Next to it, a photo. The ranger and his brother. The brother's face has been scratched out."})
        else if (Nummer <= 20):
            ZifferFund(Nummer - 18)
        else if (Nummer = 21):
            set Seiten += 1
            Fund(21, array{"A service log. “Mine train, conductor: K. Vahl.”", "Last entry, November 13, 1913: “A child is still standing on the platform. I will step off quickly and get it.”"})
        else if (Nummer <= 24):
            RadDrehen(Nummer - 22)
        else if (Nummer = 25):
            set Seiten += 1
            Fund(25, array{"A file. “Accident in shaft 13. 52 dead. The train was never found.”", "“Only survivor: conductor Konrad Vahl. He went back every night to look for them.”", "“One night he did not come back up.”"})
        else if (Nummer <= 28):
            VentilAuf(Nummer)
        else if (Nummer = 29):
            AufzugPruefen()
        else if (Nummer = 30):
            set KofferOffen = true
            Fund(30, array{"Mia's suitcase. Her name is on it, in shaky letters.", "There is a letter on top: “For you, in case you are late again. I saved you the window seat.”"})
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
            Knopf.SetInteractionText(R13Text("Safe, digit {Nummer + 1}: {Neu}"))
            SpielTon(TonKlopfen)
            if (TresorWerte[0] = 6, TresorWerte[1] = 1, TresorWerte[2] = 2, not TresorOffen?):
                set TresorOffen = true
                KnopfAus(35)
                KnopfAus(36)
                KnopfAus(37)
                KnopfAn(17)
                SpielTon(TonMetall)
                Rufe("Click. The safe is open.", 3.0)
                Aufgabe("Take the key from the safe")

    # Kinderzimmer: Sonne, Meer, Gras = Gelb, Blau, Gruen
    KlotzDruecken(Farbe:int):void =
        if (not ZimmerGeloest?):
            SpielTon(TonKlopfen)
            if (Farbe = KlotzSchritt + 1):
                set KlotzSchritt += 1
                Rufe("The block lights up for a moment. {KlotzSchritt} of 3.", 2.0)
                if (KlotzSchritt >= 3):
                    set ZimmerGeloest = true
                    KnopfAn(18)
                    for (Nummer := 38..41):
                        KnopfAus(Nummer)
                    SpielTon(TonFund)
                    Rufe("A drawing on the wall is moving.", 3.0)
            else:
                set KlotzSchritt = 0
                Rufe("A child giggles: “Wrong! Start again.”", 2.5)

    # Die Tuer faellt zu, sobald jemand im Kinderzimmer steht. Nach 2 Minuten geht sie von selbst auf.
    ZimmerFalle()<suspends>:void =
        Mitte:vector3 = Ort(6, 5.2, 4.2, 0.0)
        WarteAufSpieler(Mitte, 1.6)
        if (not ZimmerGeloest?):
            SpielTon(TonMetall)
            Stelle(Zimmertuer, Ort(6, 5.25, 1.3, 0.01), 90.0)
            Rufe("The door slams shut! Mia: “First you play with me.”", 4.0)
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
            Rufe("Screen: “Passenger found.” The phone is ringing.", 4.0)
        else:
            SpielTon(TonFunk)
            if (Nummer = 43):
                Rufe("Screen: “13B. This seat is still FREE. Would you like to board?”", 4.0)
            else:
                Rufe("Screen: “Seat 12C. Died in 1988.”", 3.0)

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
                Rufe("All the candles go out. The tape recorder starts to play.", 4.0)
            else:
                set Klingeln = 0
                SpielTon(TonFluestern)
                Rufe("Children's voices: “Wrong number.”", 3.0)

    # Archiv: In welchem Jahr war das Unglueck? Steht im Dienstbuch.
    ArchivComputer(Nummer:int):void =
        if (Nummer = 46):
            KnopfAus(46)
            KnopfAus(47)
            KnopfAus(48)
            KnopfAn(25)
            SpielTon(TonFund)
            Rufe("Screen: “1913. One file found. It is in the tray.”", 4.0)
        else:
            SpielTon(TonFunk)
            Rufe("Screen: “No entries. Read the service log in the dormitory.”", 3.5)

    # Zettel sieht nur, wer ihn liest. Man kann ihn beliebig oft lesen.
    ZettelLesen(Agent:agent, Nummer:int):void =
        Texte:[]string = array:
            "RANGER STATION\n\nIf you hear voices from the tunnel:\nDo NOT answer.\nCome to the ranger's house. Keep the lights off."
            "So I don't forget the code:\n\nFirst the windows in the house.\nThen the beds.\nThen the chairs.\n\nAlways count them!"
            "E-MAIL TO HEADQUARTERS, NOT SENT\n\nIt walks around the house at night. It does nothing inside.\nI hid three records here.\nTwo are down below. Whoever knows all five\ncan call it by its NAME."
            "Miners' rules:\n\nIf the light flickers, stand still.\nIf it goes out, count to three.\nIf you hear a whistle, it is too late."
            "Mia's rule for cleaning up:\n\nFirst the sun,\nthen the sea,\nthen the grass.\n\nRed is bad!"
            "TO ALL STAFF\n\nThe child in the yellow coat is still waiting.\nPlease look up her seat on the computer.\nIt is on her boarding pass."
            "You are invited!\n\nRing the bell once\nfor every candle on my cake.\nThen you may come in."
            "ARCHIVE\n\nSearch by YEAR.\nThe year is in the last entry\nof the conductor's service log."
            "PATIENT FILE 13B\n\nPatient says he never boarded.\nPatient says he hears his sister.\nPatient has been here for a year.\n\nThe patient is YOU."
            "To everyone who ends up here:\n\nIt always walks the same round.\nWait until it has passed, then run.\nThe red suitcase is far back in the corner."
            "MAINTENANCE SHAFT 13\n\nValve 1: front left, at the very edge.\nValve 2: in the middle, right edge.\nValve 3: back left.\nValves are LOUD. Leave right away!"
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
            Rufe("{3 - Sicherungen} fuses are still missing.", 3.0)
        else if (not KofferOffen?):
            Rufe("I'm not leaving without Mia's suitcase. It must be in a corner.", 3.5)
        else:
            KnopfAus(7)
            set TorOffen = true

    GeneratorStarten():void =
        if (Kanister >= 2):
            KnopfAus(12)
            SpielTon(TonMetall)
            set GeneratorAn = true
        else:
            Rufe("The tank is empty. Fuel cans still missing: {2 - Kanister}.", 3.0)

    AufzugPruefen():void =
        if (Ventile >= 3):
            KnopfAus(29)
            set AufzugAn = true
        else:
            Rufe("No pressure. Valves still closed: {3 - Ventile}.", 3.0)

    VentilAuf(Nummer:int):void =
        KnopfAus(Nummer)
        set Ventile += 1
        SpielTon(TonMetall)
        if (Ventile >= 3):
            Aufgabe("Run to the elevator!")
            Rufe("The steam hisses. Somewhere the elevator is rattling.", 3.5)
        else:
            Aufgabe("Open 3 valves to give the elevator pressure: {Ventile} / 3")
            Rufe("That was loud. It heard you.", 3.0)
        spawn{Flackern(LichtSchacht, 3)}

    Tagebuch(Nummer:int):void =
        set Seiten += 1
        if (Nummer = 14):
            Fund(14, array{"The ranger's diary, October 2: “Voices from the tunnel again today.”", "“This time it sounded like my brother. My brother has been dead for nine years.”"})
        else if (Nummer = 15):
            Fund(15, array{"October 20: “It has no voice of its own. It borrows one.”", "“Always from someone you miss. And it always asks for a ticket.”"})
        else:
            Fund(16, array{"November 13: “The old files say who he was. If you know his name, he listens.”", "“I am going down tonight. My brother is waiting.” There are no pages after that."})

    ZifferFund(Nummer:int):void =
        if (Ziffer := Ziffern[Nummer]):
            set ZiffernGefunden += 1
            Aufgabe("Find 3 digits for the steel door: {ZiffernGefunden} / 3")
            if (Nummer = 0):
                Fund(18, array{"This is Mia's room. It looked exactly like this. Even the toy blocks.", "A drawing: two stick figures in front of a plane. One is crossed out.", "In the corner it says: “First wheel: {Ziffer}”"})
            else if (Nummer = 1):
                Fund(19, array{"The airport. Her gate. This is where she waited for me.", "Phone, Mia's voice: “Hello? It's me. The lady says I have to board now. Where are you?”", "The tape crackles. Another voice: “Second wheel: {Ziffer}”"})
            else:
                Fund(20, array{"Her birthday. The cake is still fresh. The candles are burning.", "A tape, many children singing. Then they all stop at once.", "Mia, on the tape: “Third wheel: {Ziffer}. Now blow out the candles.”"})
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
            Rufe("Mia is standing at the end of the hallway.", 3.0)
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
            Knopf.SetInteractionText(R13Text("Turn wheel {Nummer + 1}: {Neu}"))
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
            Aufgabe("Find Mia's traces: {Spuren} / 5")
            if (Nummer = 0):
                Fund(0, array{"A piece of her raincoat. Dry. But it has been raining for hours."})
            else if (Nummer = 1):
                Fund(1, array{"Mia's boarding pass, seat 13A. The date is from last year.", "And there is a hole in the middle. Like from an old ticket punch."})
            else if (Nummer = 2):
                Fund(2, array{"Mr. Spoon. Someone sewed his mouth shut.", "So he can't tell anyone."})
            else if (Nummer = 3):
                Fund(31, array{"A phone. My phone. 13 missed calls from Mia.", "All from the same morning. All from last year."})
            else:
                Fund(32, array{"The flight recorder is still running.", "Pilot: “There is someone standing in the aisle. He is not part of the crew.”", "Pilot: “He is punching the boarding passes.” Then only static."})
            if (Spuren = 2 or Spuren = 4):
                spawn{GestaltImWald()}

    SicherungFund(Nummer:int):void =
        if (Schon := SicherungWeg[Nummer], not Schon?):
            if (set SicherungWeg[Nummer] = true) {}
            set Sicherungen += 1
            KnopfAus(Nummer + 3)
            SpielTon(TonFund)
            Aufgabe("Find Mia's suitcase and 3 fuses: {Sicherungen} / 3")
            spawn{Flackern(LichtHalle, 2)}
