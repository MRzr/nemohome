import Foundation

/// English recipe ingredients (Cookidoo in English, American recipes) in Czech, so they land on
/// the list under the household's usual names: "2 cups all-purpose flour" → Hladká mouka.
/// Unknown words are left for the AI (when available) to translate.
public enum EnglishIngredients {
    /// Words that only describe the thing; dropped before looking it up.
    static let descriptors: Set<String> = [
        "fresh", "large", "small", "medium", "ripe", "organic", "chopped", "diced", "minced", "sliced", "grated",
        "finely", "roughly", "peeled", "raw", "whole", "boneless", "skinless", "cold", "warm", "softened", "melted",
        "frozen", "dried", "unsalted", "salted", "extra", "virgin", "of", "a", "an", "the", "for", "to",
        "taste", "optional", "about", "approx", "plus", "more", "serving", "garnish", "and", "or",
    ]

    /// English (singular, lower case) → Czech name as on the list. Longer phrases first.
    static let names: [(String, String)] = [
        ("all-purpose flour", "Hladká mouka"), ("all purpose flour", "Hladká mouka"), ("plain flour", "Hladká mouka"),
        ("bread flour", "Hladká mouka"), ("whole wheat flour", "Celozrnná mouka"), ("baking powder", "Prášek do pečiva"),
        ("baking soda", "Jedlá soda"), ("powdered sugar", "Moučkový cukr"), ("icing sugar", "Moučkový cukr"),
        ("brown sugar", "Třtinový cukr"), ("vanilla sugar", "Vanilkový cukr"), ("vanilla extract", "Vanilkový extrakt"),
        ("olive oil", "Olivový olej"), ("vegetable oil", "Olej"), ("sunflower oil", "Olej"), ("soy sauce", "Sójová omáčka"),
        ("tomato paste", "Rajčatový protlak"), ("tomato puree", "Rajčatový protlak"), ("canned tomato", "Loupaná rajčata"),
        ("cherry tomato", "Cherry rajčata"), ("heavy cream", "Smetana ke šlehání"), ("whipping cream", "Smetana ke šlehání"),
        ("sour cream", "Zakysaná smetana"), ("cream cheese", "Žervé"), ("cottage cheese", "Cottage"),
        ("greek yogurt", "Řecký jogurt"), ("parmesan cheese", "Parmazán"), ("cheddar cheese", "Čedar"),
        ("chicken breast", "Kuřecí prsa"), ("chicken thigh", "Kuřecí stehna"), ("ground beef", "Mleté maso"),
        ("minced meat", "Mleté maso"), ("ground meat", "Mleté maso"), ("pork loin", "Vepřová panenka"),
        ("spring onion", "Jarní cibulka"), ("green onion", "Jarní cibulka"), ("scallion", "Jarní cibulka"),
        ("red onion", "Červená cibule"), ("bell pepper", "Paprika"), ("sweet potato", "Batáty"),
        ("chili pepper", "Chilli papričky"), ("black pepper", "Pepř"), ("bay leaf", "Bobkový list"),
        ("coconut milk", "Kokosové mléko"), ("peanut butter", "Arašídové máslo"), ("dark chocolate", "Hořká čokoláda"),
        ("lemon juice", "Citrony"), ("lime juice", "Limetky"), ("orange juice", "Pomerančový džus"),
        ("chicken stock", "Bujón"), ("chicken broth", "Bujón"), ("vegetable stock", "Bujón"), ("beef stock", "Bujón"),
        ("puff pastry", "Listové těsto"), ("rolled oats", "Ovesné vločky"), ("oat", "Ovesné vločky"),
        ("flour", "Mouka"), ("sugar", "Cukr"), ("salt", "Sůl"), ("pepper", "Pepř"), ("butter", "Máslo"),
        ("margarine", "Rostlinné máslo"), ("milk", "Mléko"), ("cream", "Smetana na vaření"), ("egg", "Vejce"),
        ("yogurt", "Jogurt"), ("yoghurt", "Jogurt"), ("cheese", "Sýr"), ("mozzarella", "Mozzarella"),
        ("parmesan", "Parmazán"), ("feta", "Feta"), ("ricotta", "Ricotta"), ("mascarpone", "Mascarpone"),
        ("oil", "Olej"), ("vinegar", "Ocet"), ("honey", "Med"), ("yeast", "Droždí"), ("cocoa", "Kakao"),
        ("chocolate", "Čokoláda"), ("rice", "Rýže"), ("pasta", "Těstoviny"), ("spaghetti", "Špagety"),
        ("noodle", "Nudle"), ("couscous", "Kuskus"), ("quinoa", "Quinoa"), ("lentil", "Čočka"), ("chickpea", "Cizrna"),
        ("bean", "Fazole"), ("bread", "Chléb"), ("breadcrumb", "Strouhanka"), ("tortilla", "Tortilly"),
        ("chicken", "Kuře"), ("beef", "Hovězí"), ("pork", "Vepřové"), ("bacon", "Slanina"), ("ham", "Šunka"),
        ("sausage", "Klobása"), ("salmon", "Losos"), ("tuna", "Tuňák"), ("shrimp", "Krevety"), ("prawn", "Krevety"),
        ("cod", "Treska"), ("fish", "Ryba"), ("turkey", "Krůtí maso"), ("duck", "Kachna"), ("lamb", "Jehněčí"),
        ("onion", "Cibule"), ("garlic", "Česnek"), ("shallot", "Šalotka"), ("leek", "Pórek"), ("carrot", "Mrkev"),
        ("potato", "Brambory"), ("tomato", "Rajčata"), ("cucumber", "Okurka"), ("zucchini", "Cuketa"),
        ("courgette", "Cuketa"), ("eggplant", "Lilek"), ("aubergine", "Lilek"), ("pumpkin", "Dýně"),
        ("squash", "Dýně"), ("mushroom", "Žampiony"), ("spinach", "Špenát"), ("lettuce", "Salát"),
        ("cabbage", "Zelí"), ("broccoli", "Brokolice"), ("cauliflower", "Květák"), ("celery", "Celer"),
        ("corn", "Kukuřice"), ("pea", "Hrášek"), ("green bean", "Zelené fazolky"), ("radish", "Ředkvičky"),
        ("beetroot", "Červená řepa"), ("beet", "Červená řepa"), ("ginger", "Zázvor"), ("avocado", "Avokádo"),
        ("parsley", "Petrželka"), ("basil", "Bazalka"), ("dill", "Kopr"), ("mint", "Máta"), ("chive", "Pažitka"),
        ("cilantro", "Koriandr"), ("coriander", "Koriandr"), ("thyme", "Tymián"), ("rosemary", "Rozmarýn"),
        ("oregano", "Oregano"), ("cinnamon", "Skořice"), ("paprika", "Paprika mletá"), ("cumin", "Římský kmín"),
        ("nutmeg", "Muškátový oříšek"), ("apple", "Jablka"), ("banana", "Banány"), ("pear", "Hrušky"),
        ("orange", "Pomeranče"), ("lemon", "Citrony"), ("lime", "Limetky"), ("strawberry", "Jahody"),
        ("strawberrie", "Jahody"), ("raspberry", "Maliny"), ("raspberrie", "Maliny"), ("blueberry", "Borůvky"),
        ("blueberrie", "Borůvky"), ("cherry", "Třešně"), ("cherrie", "Třešně"), ("grape", "Hroznové víno"),
        ("pineapple", "Ananas"), ("mango", "Mango"), ("peach", "Broskve"), ("plum", "Švestky"), ("apricot", "Meruňky"),
        ("raisin", "Rozinky"), ("almond", "Mandle"), ("walnut", "Vlašské ořechy"), ("hazelnut", "Lískové ořechy"),
        ("peanut", "Arašídy"), ("cashew", "Kešu"), ("nut", "Oříšky"), ("coconut", "Kokos"), ("jam", "Džem"),
        ("ketchup", "Kečup"), ("mustard", "Hořčice"), ("mayonnaise", "Majonéza"), ("water", "Voda"),
        ("wine", "Víno"), ("red wine", "Červené víno"), ("white wine", "Bílé víno"), ("beer", "Pivo"),
        ("coffee", "Káva"), ("tea", "Čaj"), ("gelatin", "Želatina"), ("cornstarch", "Kukuřičný škrob"),
        ("starch", "Škrob"), ("tofu", "Tofu"),
    ]

    /// The Czech name for an English ingredient, or nil when it isn't one we know.
    public static func translate(_ text: String) -> String? {
        let words = text.lowercased()
            .replacingOccurrences(of: #"[^a-z\- ]"#, with: " ", options: .regularExpression)
            .split(separator: " ").map(String.init)
            .filter { !descriptors.contains($0) }
        guard !words.isEmpty, text.unicodeScalars.allSatisfy(\.isASCII) else { return nil }
        let phrase = words.map(singular).joined(separator: " ")
        // The longest known phrase inside ("2 large ripe tomatoes" → "tomato").
        let padded = " " + phrase + " "
        return names.filter { padded.contains(" " + $0.0 + " ") }
            .max { $0.0.count < $1.0.count }?.1
    }

    /// "tomatoes" → "tomato", "berries" → "berrie" (the table lists those), "leaves" → "leaf".
    static func singular(_ word: String) -> String {
        if word.hasSuffix("oes") { return String(word.dropLast(2)) }
        if word.hasSuffix("ves") { return String(word.dropLast(3)) + "f" }
        if word.hasSuffix("ss") || word.count <= 3 { return word }
        if word.hasSuffix("s") { return String(word.dropLast()) }
        return word
    }

    /// American units in metric ones: (amount in the new unit, unit). nil for units that stay.
    public static func metric(_ amount: Double, _ unit: String) -> (Double, String)? {
        switch unit.lowercased() {
        case "oz", "ounce", "ounces": return (amount * 28.35, "g")
        case "lb", "lbs", "pound", "pounds": return (amount * 453.6, "g")
        case "stick", "sticks": return (amount * 113, "g")   // of butter
        case "cup", "cups": return (amount * 240, "ml")
        case "fl oz", "fl. oz": return (amount * 29.57, "ml")
        case "pint", "pints": return (amount * 473, "ml")
        case "quart", "quarts": return (amount * 946, "ml")
        case "gallon", "gallons": return (amount * 3785, "ml")
        case "tbsp", "tablespoon", "tablespoons": return (amount, "lžíce")
        case "tsp", "teaspoon", "teaspoons": return (amount, "lžička")
        case "pinch": return (amount, "špetka")
        case "clove", "cloves": return (amount, "stroužky")
        case "can", "cans": return (amount, "plechovky")
        case "bunch": return (amount, "svazek")
        case "package", "packages", "pack": return (amount, "balení")
        case "piece", "pieces", "pcs": return (amount, "ks")
        default: return nil
        }
    }
}
