module Murdoku
  Person = Data.define(:first_name, :role, :female) do
    def initial = first_name[0]
    def to_s = first_name
    def pronoun = female ? "Sie" : "Er"
    def culprit_title = female ? "Täterin" : "Täter"
    def role_with_article = "#{female ? "die" : "der"} #{role}"
  end

  Setting = Data.define(:title, :place, :rooms, :victims, :suspects, :intros, :detective_intros)

  SETTINGS = [
    Setting.new(
      title: "Villa Seeblick",
      place: "in der Villa Seeblick am Zürichsee",
      rooms: [
        Room.furnished("Salon", "im Salon", sessel: 3, teppich: 2, tisch: 1, pflanze: 1, kommode: 1),
        Room.furnished("Küche", "in der Küche", tisch: 3, kommode: 2, pflanze: 1),
        Room.furnished("Bibliothek", "in der Bibliothek", sessel: 3, teppich: 2, tisch: 1, kommode: 1),
        Room.furnished("Wintergarten", "im Wintergarten", pflanze: 4, sessel: 2, tisch: 1),
        Room.furnished("Speisesaal", "im Speisesaal", tisch: 3, teppich: 1, pflanze: 1, kommode: 1),
        Room.furnished("Schlafzimmer", "im Schlafzimmer", bett: 3, teppich: 1, sessel: 1, kommode: 1),
        Room.furnished("Arbeitszimmer", "im Arbeitszimmer", tisch: 2, sessel: 2, kommode: 2, teppich: 1),
        Room.furnished("Weinkeller", "im Weinkeller", kommode: 3, tisch: 2, sessel: 1),
        Room.furnished("Musikzimmer", "im Musikzimmer", sessel: 3, teppich: 2, pflanze: 1, kommode: 1),
        Room.furnished("Eingangshalle", "in der Eingangshalle", teppich: 2, pflanze: 2, sessel: 1, kommode: 1),
        Room.furnished("Billardzimmer", "im Billardzimmer", tisch: 2, sessel: 2, kommode: 1, teppich: 1),
        Room.furnished("Gästezimmer", "im Gästezimmer", bett: 3, sessel: 1, teppich: 1, pflanze: 1)
      ],
      victims: [
        Person.new("Viktor", "Hausherr", false),
        Person.new("Valerie", "Erbin", true),
        Person.new("Theodor", "Fabrikant", false)
      ],
      suspects: [
        Person.new("Agnes", "Haushälterin", true),
        Person.new("Bruno", "Gärtner", false),
        Person.new("Clara", "Pianistin", true),
        Person.new("Dieter", "Notar", false),
        Person.new("Elsa", "Köchin", true),
        Person.new("Ferdinand", "Neffe", false),
        Person.new("Greta", "Sekretärin", true),
        Person.new("Hugo", "Chauffeur", false),
        Person.new("Ida", "Nichte", true),
        Person.new("Jakob", "Butler", false),
        Person.new("Klara", "Kunsthändlerin", true),
        Person.new("Leo", "Arzt", false)
      ],
      intros: [
        "Ein Gewitter tobt über dem See, als um Mitternacht ein Schrei durch die Villa hallt. %{victim}, %{victim_role}, liegt tot im Haus. Niemand hat das Haus verlassen. Wer war es?",
        "Beim Abendessen fehlt %{victim}, %{victim_role}. Eine Stunde später findet man die Leiche. Die Polizei hat jede Aussage notiert – nun liegt es an dir.",
        "Der Strom fällt aus. Als das Licht zurückkehrt, ist %{victim}, %{victim_role}, tot. Alle Anwesenden haben sich nicht vom Fleck gerührt, sagen sie."
      ],
      detective_intros: [
        "Ein Gewitter tobt über dem See, als ein Schrei durch die Villa hallt: %{victim}, %{victim_role}, ist tot. Niemand hat das Haus verlassen. Zum Glück bist du zu Gast, Detektivin %{detective}! Du hast alle Aussagen notiert. Wer war es?",
        "Beim Abendessen fehlt %{victim}, %{victim_role}. Eine Stunde später findet man die Leiche. Detektivin %{detective}, du lässt niemanden gehen und schreibst jede Aussage auf. Wer war es?",
        "Der Strom fällt aus. Als das Licht zurückkehrt, ist %{victim}, %{victim_role}, tot. Detektivin %{detective}, du zückst dein Notizbuch: Alle müssen sagen, wo sie waren."
      ]
    ),
    Setting.new(
      title: "Berghotel Alpenrose",
      place: "im Berghotel Alpenrose",
      rooms: [
        Room.furnished("Lobby", "in der Lobby", sessel: 2, teppich: 2, pflanze: 2, tisch: 1),
        Room.furnished("Bar", "in der Bar", sessel: 3, tisch: 2, kommode: 1),
        Room.furnished("Küche", "in der Küche", tisch: 3, kommode: 2, pflanze: 1),
        Room.furnished("Spa", "im Spa", sessel: 2, pflanze: 2, teppich: 1),
        Room.furnished("Skiraum", "im Skiraum", kommode: 3, sessel: 1, teppich: 1),
        Room.furnished("Leseecke", "in der Leseecke", sessel: 3, teppich: 1, kommode: 1, pflanze: 1),
        Room.furnished("Suite", "in der Suite", bett: 3, teppich: 2, sessel: 1, pflanze: 1),
        Room.furnished("Stube", "in der Stube", sessel: 3, tisch: 2, teppich: 1),
        Room.furnished("Büro", "im Büro", tisch: 2, sessel: 2, kommode: 2, pflanze: 1),
        Room.furnished("Kaminzimmer", "im Kaminzimmer", sessel: 3, teppich: 2, kommode: 1),
        Room.furnished("Wäscherei", "in der Wäscherei", kommode: 3, tisch: 2),
        Room.furnished("Terrasse", "auf der Terrasse", sessel: 2, tisch: 2, pflanze: 3)
      ],
      victims: [
        Person.new("Valentin", "Hotelier", false),
        Person.new("Vreni", "Bergführerin", true),
        Person.new("Moritz", "Skilehrer", false)
      ],
      suspects: [
        Person.new("Anna", "Rezeptionistin", true),
        Person.new("Beat", "Barkeeper", false),
        Person.new("Corinne", "Hotelgast", true),
        Person.new("Dario", "Koch", false),
        Person.new("Erika", "Masseurin", true),
        Person.new("Fritz", "Pistenfahrer", false),
        Person.new("Gabi", "Zimmermädchen", true),
        Person.new("Hans", "Hüttenwart", false),
        Person.new("Iris", "Fotografin", true),
        Person.new("Jürg", "Investor", false),
        Person.new("Käthi", "Hotelgast", true),
        Person.new("Lukas", "Snowboarder", false)
      ],
      intros: [
        "Eingeschneit! Die Passstrasse ist gesperrt, und am Morgen liegt %{victim}, %{victim_role}, tot im Hotel. Der Mörder muss noch unter den Gästen sein.",
        "Die Gondel steht still, das Telefon ist tot – und %{victim}, %{victim_role}, auch. Wer im Berghotel Alpenrose hatte Gelegenheit?",
        "Nach dem Fondue-Abend kehrt Ruhe ein. Um zwei Uhr nachts findet man %{victim}, %{victim_role}. Die Aussagen der Anwesenden liegen vor."
      ],
      detective_intros: [
        "Eingeschneit! Die Passstrasse ist gesperrt, und am Morgen liegt %{victim}, %{victim_role}, tot im Hotel. Detektivin %{detective}, du machst hier gerade Skiferien – und übernimmst den Fall.",
        "Die Gondel steht still, das Telefon ist tot – und %{victim}, %{victim_role}, auch. Detektivin %{detective}, du befragst alle Gäste im Berghotel Alpenrose. Wer war es?",
        "Nach dem Fondue-Abend findet man um zwei Uhr nachts %{victim}, %{victim_role}. Detektivin %{detective}, du hast alle Aussagen gesammelt. Wer hatte Gelegenheit?"
      ]
    )
  ].freeze
end
