import Foundation

/// The subjects of a medical programme, with the names people really use for them in English, Turkish and Arabic.
struct MedSubject {
    let key: String
    /// The short name used when SlidePace makes the subject.
    let name: String
    /// Whole names (folded). A line that is only one of these is a subject line.
    let names: [String]
    /// How it is called in group messages (folded).
    let spoken: [String]
    /// Words in a lecture's title that give the subject away.
    let hints: [String]

    static let all: [MedSubject] = [
        .init(key: "pathology", name: "Pathology", names: ["pathology", "medical pathology", "patoloji", "tibbi patoloji"], spoken: ["patho", "path", "pathology", "باثو", "باثولوجي", "الباثو", "باثا", "علم الامراض", "بثولوجي"], hints: ["pathology of", "histology", "morphology", "histopathology"]),
        .init(key: "pharmacology", name: "Pharmacology", names: ["pharmacology", "medical pharmacology", "farmakoloji", "tibbi farmakoloji"], spoken: ["pharma", "pharmacology", "farma", "فارما", "الفارما", "فارماكولوجي", "ادويه", "الادويه", "فارم"], hints: ["drugs", "drug use", "antibiotics", "medicines", "laxatives", "antiemetic", "anticoagulants", "pharmacology"]),
        .init(key: "microbiology", name: "Microbiology", names: ["microbiology", "medical microbiology", "mikrobiyoloji", "tibbi mikrobiyoloji"], spoken: ["micro", "microbiology", "مايكرو", "المايكرو", "ميكرو", "مايكروبيولوجي", "احياء دقيقه"], hints: ["parasites", "viruses", "bacteria", "fungi", "virology"]),
        .init(key: "infectious", name: "Infectious Diseases", names: ["infectious diseases", "infectious dis", "infectious diseases clinical microbiology", "infectious diseases clin microbiology", "infectious diseases and clinical microbiology", "enfeksiyon hastaliklari"], spoken: ["infectious", "infection", "enfeksiyon", "انفكشس", "معديه", "المعديه", "انفكشن", "امراض معديه"], hints: ["infections of", "viral hepatit", "brucellosis", "hiv", "sepsis"]),
        .init(key: "internal", name: "Internal Medicine", names: ["internal medicine", "ic hastaliklari", "dahiliye", "medicine", "gastroenterology", "nephrology", "endocrinology", "rheumatology"], spoken: ["internal", "internal medicine", "dahiliye", "باطنيه", "الباطنيه", "باطنه", "داخليه", "الباطنه", "انترنال"], hints: []),
        .init(key: "surgery", name: "Surgery", names: ["surgery", "general surgery", "genel cerrahi", "cerrahi", "thoracic surgery", "cardiovascular surgery"], spoken: ["surgery", "cerrahi", "جراحه", "الجراحه", "سيرجري", "سرجري"], hints: ["surgical treatment", "surgery of", "surgical"]),
        .init(key: "pediatrics", name: "Pediatrics", names: ["pediatrics", "paediatrics", "child health and diseases", "cocuk sagligi ve hastaliklari", "pediatri"], spoken: ["pedia", "pediatrics", "paediatrics", "pediatri", "اطفال", "الاطفال", "بيديا", "بيدياتركس"], hints: ["in childhood", "in children", "newborn", "congenital"]),
        .init(key: "radiology", name: "Radiology", names: ["radiology", "radyoloji", "diagnostic radiology"], spoken: ["radio", "radiology", "radyoloji", "اشعه", "الاشعه", "راديولوجي", "راديو"], hints: ["radiology", "radiological", "imaging"]),
        .init(key: "genetics", name: "Genetics", names: ["genetics", "medical genetics", "tibbi genetik"], spoken: ["genetics", "genetik", "جينات", "جينتكس", "وراثه", "الوراثه", "الجينات"], hints: ["genetics", "gene therapy", "chromosom"]),
        .init(key: "oncology", name: "Oncology", names: ["oncology", "medical oncology", "tibbi onkoloji"], spoken: ["onco", "oncology", "onkoloji", "اونكو", "اورام", "الاورام", "اونكولوجي"], hints: ["cancers of", "chemotherapy", "tumour markers"]),
        .init(key: "cardiology", name: "Cardiology", names: ["cardiology", "kardiyoloji"], spoken: ["cardio", "cardiology", "kardiyoloji", "كارديو", "الكارديو", "قلب", "القلب", "كارديولوجي"], hints: ["arrhythmia", "ecg", "electrocardio"]),
        .init(key: "pulmonary", name: "Pulmonary Medicine", names: ["pulmonary medicine", "chest diseases", "pulmonology", "gogus hastaliklari"], spoken: ["pulmo", "pulmonary", "chest", "gogus", "صدريه", "الصدريه", "بلمونري", "رئه"], hints: ["pulmonary function"]),
        .init(key: "ent", name: "ENT", names: ["ent", "otorhinolaryngology", "ear nose throat", "ear nose and throat", "kulak burun bogaz", "kbb"], spoken: ["ent", "kbb", "انف واذن", "انف واذن وحنجره", "اي ان تي"], hints: []),
        .init(key: "anatomy", name: "Anatomy", names: ["anatomy", "anatomi"], spoken: ["anatomy", "anatomi", "اناتومي", "تشريح", "التشريح", "الاناتومي"], hints: ["anatomy of"]),
        .init(key: "histology", name: "Histology", names: ["histology", "histology and embryology", "histology embryology", "histoloji ve embriyoloji", "embryology"], spoken: ["histo", "histology", "هستو", "الهستو", "هستولوجي", "امبريو"], hints: ["embryology"]),
        .init(key: "physiology", name: "Physiology", names: ["physiology", "fizyoloji"], spoken: ["physio", "physiology", "fizyoloji", "فسيو", "الفسيو", "فيزيولوجي", "فسيولوجي", "فيزيو"], hints: ["physiology of"]),
        .init(key: "biochemistry", name: "Biochemistry", names: ["biochemistry", "medical biochemistry", "tibbi biyokimya", "biyokimya"], spoken: ["biochem", "biochemistry", "biyokimya", "بايو كيم", "بايوكيم", "بيوكيم", "كيمياء حيويه", "الكيمياء الحيويه"], hints: ["metabolism of"]),
        .init(key: "biophysics", name: "Biophysics", names: ["biophysics", "biyofizik"], spoken: ["biophysics", "biophys", "بايوفيزكس", "بايو فيزكس", "فيزياء حيويه"], hints: []),
        .init(key: "biology", name: "Medical Biology", names: ["medical biology", "biology", "tibbi biyoloji"], spoken: ["biology", "بايولوجي", "احياء"], hints: []),
        .init(key: "biostatistics", name: "Biostatistics", names: ["biostatistics", "biyoistatistik"], spoken: ["biostat", "biostatistics", "احصاء", "بايوستات"], hints: ["statistic"]),
        .init(key: "publichealth", name: "Public Health", names: ["public health", "halk sagligi", "community medicine"], spoken: ["public health", "halk sagligi", "صحه عامه", "الصحه العامه", "ببلك هلث", "طب المجتمع"], hints: ["epidemiology"]),
        .init(key: "neurology", name: "Neurology", names: ["neurology", "noroloji", "neurosurgery"], spoken: ["neuro", "neurology", "noroloji", "نيورو", "اعصاب", "الاعصاب"], hints: ["epilepsy", "stroke"]),
        .init(key: "psychiatry", name: "Psychiatry", names: ["psychiatry", "psikiyatri", "mental health"], spoken: ["psych", "psychiatry", "psikiyatri", "نفسيه", "سايكو", "سايكاتري"], hints: ["psychosis"]),
        .init(key: "obgyn", name: "Obstetrics & Gynaecology", names: ["obstetrics and gynecology", "obstetrics and gynaecology", "obstetrics gynecology", "kadin hastaliklari ve dogum", "gynecology"], spoken: ["obgyn", "ob gyn", "gyna", "نسا", "نساء", "نسائيه", "قاينا"], hints: ["pregnancy and labour"]),
        .init(key: "urology", name: "Urology", names: ["urology", "uroloji"], spoken: ["uro", "urology", "uroloji", "يورو", "مسالك"], hints: []),
        .init(key: "dermatology", name: "Dermatology", names: ["dermatology", "dermatoloji"], spoken: ["derma", "dermatology", "جلديه", "الجلديه", "ديرما"], hints: []),
        .init(key: "ophthalmology", name: "Ophthalmology", names: ["ophthalmology", "goz hastaliklari"], spoken: ["ophthal", "ophthalmology", "عيون", "العيون"], hints: []),
        .init(key: "orthopedics", name: "Orthopaedics", names: ["orthopedics", "orthopaedics", "orthopedics and traumatology", "ortopedi"], spoken: ["ortho", "ortopedi", "عظام", "العظام", "اورثو"], hints: ["fractures"]),
        .init(key: "anesthesiology", name: "Anaesthesiology", names: ["anesthesiology", "anaesthesiology", "anesthesiology and reanimation", "anesteziyoloji ve reanimasyon"], spoken: ["anesthesia", "anestezi", "تخدير", "التخدير"], hints: ["anaesthesia", "anesthesia", "life support"]),
        .init(key: "nuclear", name: "Nuclear Medicine", names: ["nuclear medicine", "nukleer tip"], spoken: ["nuclear", "طب نووي"], hints: ["scintigraphy", "pet ct"]),
        .init(key: "forensic", name: "Forensic Medicine", names: ["forensic medicine", "adli tip"], spoken: ["forensic", "طب شرعي"], hints: ["autopsy"]),
        .init(key: "family", name: "Family Medicine", names: ["family medicine", "aile hekimligi"], spoken: ["family medicine", "طب اسره", "طب الاسره"], hints: []),
        .init(key: "ethics", name: "Medical Ethics", names: ["medical ethics", "history of medicine and ethics", "deontology", "tip etigi"], spoken: ["ethics", "اخلاقيات"], hints: ["ethic"]),
        .init(key: "informatics", name: "Health Informatics", names: ["health informatics", "medical informatics"], spoken: ["informatics", "معلوماتيه"], hints: []),
        .init(key: "immunology", name: "Immunology", names: ["immunology", "immunoloji", "allergy and immunology"], spoken: ["immuno", "immunology", "مناعه", "المناعه", "اميونو"], hints: ["immunity"]),
        .init(key: "haematology", name: "Haematology", names: ["hematology", "haematology", "hematoloji"], spoken: ["hema", "hematology", "هيما", "امراض الدم"], hints: ["leukaemia", "leukemia", "lymphoma"]),
    ]

    static func plain(_ s: String) -> String {
        ScheduleDates.fold(s).map { $0.isLetter || $0.isNumber ? $0 : " " }.reduce(into: "") { $0.append($1) }.split(separator: " ").joined(separator: " ")
    }

    private static let filler: Set<String> = ["medical", "clinical", "clin", "department", "dept", "of", "and", "the", "diseases", "disease", "dis", "general", "lecture", "course", "ve", "tibbi", "anabilim", "dali", "a", "d", "medicine", "practical", "lab"]

    /// The subject when the whole line is a subject's name ("Medical Pathology"), nil for anything longer.
    static func subject(ofLine line: String) -> MedSubject? {
        let p = plain(line)
        guard !p.isEmpty, p.count < 60 else { return nil }
        if let s = all.first(where: { $0.names.contains(p) }) { return s }
        let words = p.split(separator: " ").map(String.init).filter { !filler.contains($0) }
        guard !words.isEmpty, words.count <= 4 else { return nil }
        let core = words.joined(separator: " ")
        for s in all where s.names.contains(where: { n in n.split(separator: " ").map(String.init).filter { !filler.contains($0) }.joined(separator: " ") == core }) { return s }
        return nil
    }

    /// The same subject under any of its names: "Medical Pathology", "Patho" and "باثو" are one.
    static func key(for name: String) -> String {
        if let s = subject(ofLine: name) { return s.key }
        let p = plain(name)
        if let s = all.first(where: { $0.spoken.contains(p) }) { return s.key }
        // "Pathology 304", "Patho - committee 3"
        let words = p.split(separator: " ").map(String.init).filter { Int($0) == nil && !["committee", "med"].contains($0) }.joined(separator: " ")
        if words != p, !words.isEmpty { return key(for: words) }
        return p
    }

    /// A guess from the title when the document doesn't say the subject.
    static func guess(title: String) -> MedSubject? {
        let p = plain(title)
        if p.contains("surgical treatment") || p.hasPrefix("surgery of") { return all.first { $0.key == "surgery" } }
        return all.first { s in s.hints.contains { p.contains($0) } }
    }

    /// Subjects named anywhere in a message (longest names first).
    static func mentioned(in folded: String) -> [MedSubject] {
        let text = " " + plain(folded) + " "
        var hits: [(MedSubject, Int)] = []
        for s in all {
            let best = (s.spoken + s.names).filter { n in
                text.contains(" \(n) ") || (n.first.map { $0 >= "\u{0600}" } == true && ["و", "ال", "بال", "لل", "حق ال", "ب", "ل"].contains { text.contains(" \($0)\(n) ") })
            }.map(\.count).max()
            if let best { hits.append((s, best)) }
        }
        // "internal medicine" also contains "medicine"; "general surgery" is only surgery
        return hits.sorted { $0.1 > $1.1 }.map(\.0)
    }
}
