//
//  QuestionBank.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 28/12/2026.
//

import Foundation

// Ready-made questions for each category, so a game doesn't need a quiz.
// One question per line: level | question | right answer | three wrong answers | why.
// The answers are mixed up when a game is made.
enum QuestionBank {
    static func questions(in category: CategoryToken) -> [LiveQuestion] { all[category] ?? [] }

    // The newer questions go after the first ones, so the ids already saved
    // in players' seen lists still point at the same questions.
    static let all: [CategoryToken: [LiveQuestion]] = [
        .reasoning: parse(reasoning + "\n" + moreReasoning, .reasoning),
        .memory: parse(memory + "\n" + moreMemory, .memory),
        .creativity: parse(creativity + "\n" + moreCreativity, .creativity),
        .language: parse(language + "\n" + moreLanguage, .language),
        .general: parse(general + "\n" + moreGeneral, .general)
    ]

    static var totalCount: Int { all.values.reduce(0) { $0 + $1.count } }

    private static func parse(_ text: String, _ category: CategoryToken) -> [LiveQuestion] {
        text.split(separator: "\n").enumerated().compactMap { index, line in
            let parts = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 7 else { return nil }
            let level: Difficulty = parts[0] == "E" ? .easy : parts[0] == "H" ? .hard : .medium
            return LiveQuestion(id: "bank-\(category.rawValue)-\(index + 1)", text: parts[1],
                                options: Array(parts[2...5]), correctIndex: 0, explanation: parts[6],
                                category: category, difficulty: level)
        }
    }

    private static let reasoning = """
    E|What comes next? 4, 8, 12, 16, ?|20|18|22|24|Add 4 each time.
    E|What comes next? 30, 25, 20, 15, ?|10|5|12|14|Subtract 5 each time.
    E|Which one doesn't belong?|Carrot|Apple|Banana|Grape|A carrot is a vegetable, the others are fruit.
    E|Tom is taller than Sara. Sara is taller than Ali. Who is the shortest?|Ali|Tom|Sara|You can't tell|The order is Tom, Sara, Ali.
    E|If today is Monday, what day is it in 3 days?|Thursday|Wednesday|Friday|Tuesday|Tuesday, Wednesday, Thursday.
    E|Hand is to glove as foot is to…|Sock|Leg|Toe|Hat|A glove covers a hand and a sock covers a foot.
    E|What comes next? A, C, E, G, ?|I|H|J|K|Skip one letter each time.
    E|How many sides do two triangles have together?|6|3|5|9|Each triangle has 3 sides.
    E|What is half of 90?|45|40|50|35|45 + 45 = 90.
    E|Bird is to nest as bee is to…|Hive|Honey|Flower|Web|A bee lives in a hive.
    E|Which number is even?|38|27|51|93|An even number ends in 0, 2, 4, 6 or 8.
    E|What comes next? 1, 10, 100, ?|1,000|110|200|500|Multiply by 10.
    M|What comes next? 3, 5, 9, 17, ?|33|25|31|35|Double the number and subtract 1.
    M|What comes next? 81, 27, 9, 3, ?|1|0|2|6|Divide by 3 each time.
    M|A shirt costs 20 after a 50% discount. What was the full price?|40|30|25|10|20 is half of 40.
    M|All roses are flowers. Some flowers fade quickly. What must be true?|All roses are flowers|All roses fade quickly|No roses fade|All flowers are roses|Only the first sentence is certain.
    M|What comes next? 2, 3, 5, 7, 11, ?|13|12|14|15|These are prime numbers.
    M|If 3 pens cost 6, how much do 7 pens cost?|14|12|21|18|Each pen costs 2.
    M|What comes next? Z, X, V, T, ?|R|S|Q|P|Go back two letters each time.
    M|A clock shows 3:00. What is the angle between the hands?|90°|60°|120°|45°|Each hour is 30° and 3 × 30 = 90.
    M|You face north and turn right twice. Where are you facing?|South|East|West|North|North, then east, then south.
    M|Which number is missing? 6, 12, ?, 24, 30|18|16|20|22|Add 6 each time.
    M|A train travels 60 km in 45 minutes. What is its speed?|80 km/h|60 km/h|75 km/h|90 km/h|60 ÷ 0.75 = 80.
    M|What is 15% of 200?|30|15|20|35|10% is 20 and 5% is 10.
    M|Book is to reading as fork is to…|Eating|Kitchen|Spoon|Cooking|You use a fork for eating.
    M|How many squares are in a 2 × 2 grid, counting every size?|5|4|6|8|Four small ones and one big one.
    M|What comes next? 1, 8, 27, 64, ?|125|100|81|128|These are cube numbers, 5³ = 125.
    H|What comes next? 2, 5, 11, 23, ?|47|46|35|45|Double the number and add 1.
    H|What comes next? 1, 2, 6, 24, ?|120|48|96|144|Multiply by 2, 3, 4, then 5.
    H|5 machines make 5 toys in 5 minutes. How long do 100 machines need for 100 toys?|5 minutes|100 minutes|20 minutes|1 minute|Each machine makes one toy in 5 minutes.
    H|A bat and a ball cost 1.10 together. The bat costs 1 more than the ball. How much is the ball?|0.05|0.10|0.15|0.01|0.05 + 1.05 = 1.10.
    H|How many times do a clock's hands overlap in 12 hours?|11|12|10|24|They meet about every 65 minutes.
    H|Lilies on a lake double every day and cover it on day 30. When was it half covered?|Day 29|Day 15|Day 28|Day 25|It doubles in the last day.
    H|What comes next? 7, 10, 16, 28, ?|52|40|46|56|Add 3, 6, 12, then 24.
    H|If no cats are dogs and all poodles are dogs, then…|No poodles are cats|Some cats are poodles|All dogs are poodles|Some poodles are cats|Poodles are dogs, and no dog is a cat.
    H|Two numbers add up to 20 and their difference is 6. What is the bigger one?|13|14|12|16|13 + 7 = 20 and 13 − 7 = 6.
    H|What is the sum of the numbers from 1 to 20?|210|200|190|220|20 × 21 ÷ 2 = 210.
    H|A code turns CAT into DBU. What does it turn DOG into?|EPH|CNF|EPG|FQI|Each letter moves one place forward.
    H|What comes next? 1, 4, 10, 22, ?|46|44|34|40|Double the number and add 2.
    H|You roll two dice. What is the most likely total?|7|6|8|12|Six of the 36 results add up to 7.
    """

    private static let general = """
    E|Which animal is the largest on Earth?|Blue whale|Elephant|Giraffe|Great white shark|A blue whale can be 30 metres long.
    E|What is the capital of France?|Paris|Lyon|Nice|Marseille|Paris is on the river Seine.
    E|How many days are in a leap year?|366|365|364|367|February has 29 days.
    E|What do bees make?|Honey|Milk|Silk|Wool|They make it from flower nectar.
    E|Which planet is closest to the Sun?|Mercury|Venus|Earth|Mars|Mercury goes round the Sun in 88 days.
    E|What is frozen water called?|Ice|Steam|Fog|Dew|Water freezes at 0 °C.
    E|Which continent is Egypt in?|Africa|Europe|South America|Australia|Egypt is in the north-east of Africa.
    E|How many colours are usually named in a rainbow?|7|5|6|8|Red, orange, yellow, green, blue, indigo and violet.
    E|What is the capital of Bahrain?|Manama|Muharraq|Riffa|Doha|Manama is Bahrain's largest city.
    E|Which organ pumps blood around the body?|Heart|Lungs|Liver|Brain|It beats about 100,000 times a day.
    E|How many players of one team are on the pitch in football?|11|10|9|12|Ten outfield players and a goalkeeper.
    E|Which animal is known for changing its colour?|Chameleon|Lion|Penguin|Horse|Chameleons change colour to signal and to keep warm.
    M|Which is the longest river in South America?|Amazon|Paraná|Orinoco|Magdalena|It is about 6,400 km long.
    M|Who painted the Mona Lisa?|Leonardo da Vinci|Michelangelo|Raphael|Vincent van Gogh|He painted it in the early 1500s.
    M|What is the chemical symbol for gold?|Au|Ag|Go|Gd|It comes from the Latin word aurum.
    M|In which year did the Titanic sink?|1912|1905|1920|1898|It hit an iceberg in April 1912.
    M|Which country gave the USA the Statue of Liberty?|France|England|Spain|Italy|It was opened in New York in 1886.
    M|What is the hardest natural material?|Diamond|Iron|Granite|Quartz|Diamond is 10 on the Mohs scale.
    M|Which planet has the shortest day?|Jupiter|Earth|Mars|Mercury|It turns once in about 10 hours.
    M|What is the capital of Australia?|Canberra|Sydney|Melbourne|Perth|It was chosen as a compromise between Sydney and Melbourne.
    M|How many bones does an adult human have?|206|180|250|300|Babies have more, and some grow together.
    M|Which gas is most of the air we breathe?|Nitrogen|Oxygen|Carbon dioxide|Hydrogen|Air is about 78% nitrogen.
    M|Who wrote Romeo and Juliet?|William Shakespeare|Charles Dickens|Jane Austen|Mark Twain|He wrote it in the 1590s.
    M|Which desert covers much of North Africa?|Sahara|Gobi|Kalahari|Atacama|It is the largest hot desert.
    M|What currency is used in Japan?|Yen|Won|Yuan|Baht|One yen is written as ¥1.
    M|Which blood cells fight infections?|White blood cells|Red blood cells|Platelets|Plasma|They are part of the immune system.
    M|Which ancient wonder is still standing?|Great Pyramid of Giza|Colossus of Rhodes|Hanging Gardens|Lighthouse of Alexandria|It is about 4,500 years old.
    H|Who was the first woman to win a Nobel Prize?|Marie Curie|Rosalind Franklin|Ada Lovelace|Dorothy Hodgkin|She won in physics in 1903.
    H|What is the smallest country in the world?|Vatican City|Monaco|San Marino|Malta|It is less than half a square kilometre.
    H|Which element has the atomic number 1?|Hydrogen|Helium|Oxygen|Carbon|A hydrogen atom has one proton.
    H|In which year did the Berlin Wall fall?|1989|1991|1985|1979|It opened on 9 November 1989.
    H|Which is the deepest part of the ocean?|Mariana Trench|Java Trench|Puerto Rico Trench|Tonga Trench|It is almost 11 km deep.
    H|Who invented the World Wide Web?|Tim Berners-Lee|Bill Gates|Steve Jobs|Alan Turing|He proposed it at CERN in 1989.
    H|Which scale measures how acidic something is?|pH|Richter|Kelvin|Beaufort|7 is neutral, and lower is more acidic.
    H|Which city was called Constantinople?|Istanbul|Athens|Cairo|Rome|It was the capital of the Byzantine Empire.
    H|How long does sunlight take to reach Earth?|About 8 minutes|About 1 second|About 1 hour|About 1 day|The Sun is about 150 million km away.
    H|What is the capital of Canada?|Ottawa|Toronto|Vancouver|Montreal|Ottawa is in the province of Ontario.
    H|Which part of a cell makes most of its energy?|Mitochondria|Nucleus|Ribosome|Cell wall|They are called the powerhouse of the cell.
    H|Which mathematician wrote the Elements?|Euclid|Pythagoras|Archimedes|Plato|It was used to teach geometry for 2,000 years.
    H|What does DNA stand for?|Deoxyribonucleic acid|Dinitrogen acid|Dynamic nuclear acid|Double nitric acid|It carries the instructions of living things.
    """

    private static let language = """
    E|Which word means the opposite of "hot"?|Cold|Warm|Dry|Bright|Cold and hot are opposites.
    E|What is the plural of "child"?|Children|Childs|Childes|Childrens|It is an irregular plural.
    E|Which word is a verb?|Run|Table|Blue|Quickly|A verb is an action.
    E|Which word means "happy"?|Glad|Angry|Tired|Bored|Glad and happy mean the same.
    E|Choose the right word: She ___ to school every day.|goes|go|going|gone|She, he and it take -s or -es.
    E|Which sentence is correct?|I have two dogs.|I has two dogs.|I having two dogs.|I haves two dogs.|I goes with have.
    E|Which word is an adjective?|Tall|Sing|Slowly|Car|An adjective describes a noun.
    E|What is the past tense of "eat"?|Ate|Eated|Eaten|Eating|Eat, ate, eaten.
    E|Which word rhymes with "light"?|Night|Late|Lift|Loud|Both end with the same sound.
    E|Which one is a question word?|Where|There|Here|Very|Where asks about a place.
    E|What is the opposite of "ancient"?|Modern|Old|Huge|Quiet|Ancient means very old.
    M|Which word is spelled correctly?|Necessary|Neccessary|Necesary|Neccesary|One c and two s.
    M|Choose the right word: Their house is bigger ___ ours.|than|then|that|as|Use than to compare.
    M|What does "to break the ice" mean?|To start a friendly talk|To destroy something|To feel cold|To stop working|It makes people feel relaxed.
    M|Which word means "to make bigger"?|Enlarge|Reduce|Repeat|Ignore|The word large is inside it.
    M|Choose the right word: It's raining, ___ take an umbrella.|so|but|or|because|So shows a result.
    M|What is a synonym of "brave"?|Courageous|Careful|Curious|Calm|Both mean not afraid.
    M|Which prefix makes "possible" mean the opposite?|im-|un-|dis-|in-|Impossible means not possible.
    M|What is the past participle of "write"?|Written|Wrote|Writed|Writing|Write, wrote, written.
    M|Which sentence uses the apostrophe correctly?|The dog's tail is long.|The dogs tail's is long.|The dogs' tail are long.|The dog tail's is long.|One dog has the tail, so it is dog's.
    M|What does "once in a blue moon" mean?|Very rarely|Every month|At night|Very often|A blue moon doesn't happen often.
    M|Which word is a noun?|Freedom|Freely|Free|Freed|A noun can be an idea.
    M|What do you call a word with the opposite meaning?|Antonym|Synonym|Homonym|Acronym|Big and small are antonyms.
    M|Choose the right word: Neither Sam ___ Mia came.|nor|or|and|but|Neither goes with nor.
    M|Which word sounds the same as "their"?|There|Then|Three|These|Words that sound the same are homophones.
    H|What does "ambiguous" mean?|Having more than one meaning|Very large|Easy to see|Full of energy|An ambiguous sentence can be understood in two ways.
    H|Choose the right words: If I ___ you, I would apologise.|were|am|was being|will be|Were is used for something unreal.
    H|What is the figure of speech in "as brave as a lion"?|Simile|Metaphor|Irony|Hyperbole|A simile compares with as or like.
    H|What does "meticulous" mean?|Very careful about details|Very lazy|Very loud|Very generous|Meticulous work has few mistakes.
    H|How do you spell the word for "to give someone a place to stay"?|Accommodate|Acommodate|Accomodate|Acomodate|Two c and two m.
    H|What does the prefix "bene-" mean?|Good|Bad|Before|Against|As in benefit and benevolent.
    H|Which sentence is in the passive voice?|The cake was eaten by Tom.|Tom ate the cake.|Tom is eating the cake.|Tom will eat the cake.|The cake receives the action.
    H|What does "to cut corners" mean?|To do something badly to save time|To drive fast|To share equally|To change direction|It usually means lower quality.
    H|What is a word that reads the same backwards?|Palindrome|Anagram|Acronym|Oxymoron|For example level or radar.
    H|What does "reluctant" mean?|Not willing|Very excited|Well known|Very quick|A reluctant person doesn't really want to do it.
    H|"Deafening silence" is an example of what?|Oxymoron|Rhyme|Simile|Alliteration|Two opposite words are put together.
    """

    private static let memory = """
    E|Read once: red, green, blue. Which colour was in the middle?|Green|Red|Blue|Yellow|Green came second.
    E|How many letters are in the English alphabet?|26|24|25|28|From A to Z.
    E|Which month comes after August?|September|October|July|June|July, August, September.
    E|What are the three primary colours of paint?|Red, yellow, blue|Red, green, white|Blue, black, pink|Green, orange, purple|Other colours can be mixed from them.
    E|What helps you remember something for longer?|Practising it again later|Reading it once|Skipping sleep|Rushing|Repeating with breaks makes memories stronger.
    E|Which day comes before Sunday?|Saturday|Monday|Friday|Thursday|Friday, Saturday, Sunday.
    E|How many months have 31 days?|7|6|5|8|January, March, May, July, August, October and December.
    E|How many minutes are in two hours?|120|100|60|140|2 × 60 = 120.
    E|What colour do you get from blue and yellow?|Green|Purple|Orange|Brown|Mix the two paints and you get green.
    E|How many wheels does a tricycle have?|3|2|4|6|Tri means three.
    M|Which part of the brain is most linked to making new memories?|Hippocampus|Cerebellum|Brain stem|Optic nerve|Its shape looks like a seahorse.
    M|About how many things can short-term memory hold at once?|7|2|20|50|A famous study found 7, plus or minus 2.
    M|What is a mnemonic?|A trick to remember something|A brain disease|A kind of dream|A maths rule|For example a rhyme or a phrase.
    M|Which phrase helps with the order of the rainbow's colours?|Richard Of York Gave Battle In Vain|My Very Easy Method|Never Eat Shredded Wheat|Every Good Boy Deserves|Each first letter is a colour.
    M|"Never Eat Shredded Wheat" helps you remember what?|Compass directions|Planets|Music notes|Seasons|North, East, South, West.
    M|Splitting a phone number into small groups is called…|Chunking|Mapping|Scanning|Linking|Small groups are easier to hold in memory.
    M|When does the brain strengthen many of the day's memories?|During sleep|While eating|While running|While talking|Good sleep helps you learn.
    M|Which sense is often linked to strong old memories?|Smell|Touch|Taste of water|Balance|A smell can bring back a memory very quickly.
    M|Read once: 7, 2, 9, 4. What is the sum of the first and last?|11|9|13|16|7 + 4 = 11.
    M|Read once: Ana, Ben, Cara, Dan. Who came just before Dan?|Cara|Ben|Ana|Nobody|Cara was third.
    M|Remembering how to ride a bike is which kind of memory?|Procedural|Episodic|Visual|Short-term|It is memory for skills.
    M|Which order is alphabetical?|Lemon, lime, melon, orange|Lime, lemon, melon, orange|Melon, lemon, lime, orange|Orange, melon, lime, lemon|Le comes before li.
    H|Remembering your last birthday is which kind of memory?|Episodic|Procedural|Semantic|Working|It is memory for events in your life.
    H|What do we call remembering facts, like capitals?|Semantic memory|Episodic memory|Muscle memory|Sensory memory|It is knowledge about the world.
    H|Who measured how fast people forget, the "forgetting curve"?|Hermann Ebbinghaus|Sigmund Freud|Ivan Pavlov|Isaac Newton|He tested himself in the 1880s.
    H|What is the "method of loci"?|Placing things you want to remember in a familiar place|Writing notes twice|Learning with music|Reading backwards|It is also called a memory palace.
    H|People remember the first and last items of a list best. What is this called?|Serial position effect|Placebo effect|Butterfly effect|Domino effect|The middle of a list is forgotten first.
    H|Which study method usually works best?|Testing yourself over several days|Reading the text again in one night|Highlighting everything|Copying the book|Recall with breaks beats reading again.
    M|Read once: 3, 8, 1, 6, 5. Which number was in the middle?|1|8|6|5|The third of five numbers.
    M|Read once: K, 4, M, 9, T. Which letter came second?|M|K|T|9|The letters are K, M, T.
    """

    private static let creativity = """
    E|Which two colours make orange?|Red and yellow|Blue and red|Green and blue|Yellow and blue|Orange sits between them on the colour wheel.
    E|What is origami?|Folding paper|Carving wood|Painting glass|Weaving cloth|It is a Japanese art.
    E|What do you call a drawing of yourself?|Self-portrait|Landscape|Still life|Cartoon|Many painters made them.
    E|Which tool does a sculptor often use?|Chisel|Violin|Telescope|Compass|It cuts stone or wood.
    E|In a brainstorm, what should you do first?|Collect many ideas|Pick the best idea|Criticise ideas|Work out the cost|Judging comes later.
    E|How many strings does a normal guitar have?|6|4|5|8|From low E to high E.
    E|What has hands but can't clap?|A clock|A robot|A glove|A tree|It has an hour hand and a minute hand.
    E|What gets wetter the more it dries?|A towel|The sun|A sponge cake|Paper|A towel dries you and gets wet.
    E|Which art uses small pieces of stone or glass?|Mosaic|Graffiti|Sketch|Collage|The pieces are called tiles.
    E|What is a picture made by sticking pieces together called?|Collage|Statue|Engraving|Fresco|The word comes from the French for glue.
    M|What has keys but can't open locks?|A piano|A map|A door|A safe|A piano has 88 keys.
    M|Who painted The Starry Night?|Vincent van Gogh|Claude Monet|Pablo Picasso|Salvador Dalí|He painted it in 1889.
    M|What has a neck but no head?|A bottle|A shirt button|A snake|A spoon|The thin part of a bottle is its neck.
    M|What was Velcro inspired by?|Burrs stuck to a dog|Spider webs|Fish scales|Bird feathers|George de Mestral looked at them under a microscope.
    M|What is a storyboard used for?|Planning a film scene by scene|Printing a book|Recording music|Building a stage|It looks like a comic strip.
    M|Colours opposite each other on the colour wheel are…|Complementary|Primary|Neutral|Warm|They stand out next to each other.
    M|The more you take, the more you leave behind. What are they?|Footsteps|Photos|Coins|Breaths|Every step leaves a footprint.
    M|Which art movement did Picasso help to start?|Cubism|Impressionism|Baroque|Pop art|It shows objects from many sides at once.
    M|What is a haiku?|A short Japanese poem|A dance|A painting style|A long novel|It usually has 5, 7 and 5 syllables.
    M|What is a first, simple version of an invention called?|Prototype|Patent|Blueprint|Trademark|It is made to test the idea.
    M|What can you hold without touching it?|A conversation|A ball|A book|A cup|You hold a conversation by talking.
    M|Which instrument has black and white keys?|Piano|Flute|Drum|Trumpet|The black keys play sharps and flats.
    H|Who is known for the "Campbell's Soup Cans"?|Andy Warhol|Frida Kahlo|Banksy|Henri Matisse|It is a famous work of pop art.
    H|What does "SCAMPER" help you do?|Find new ideas from an old one|Learn a dance|Mix paint|Write music|Substitute, combine, adapt and more.
    H|What is thinking of many different answers called?|Divergent thinking|Convergent thinking|Critical thinking|Linear thinking|Convergent thinking picks one answer.
    H|What is negative space in a picture?|The empty area around the subject|The darkest colour|A mistake|The frame|Artists use it to shape the image.
    H|Which building did Antoni Gaudí design?|Sagrada Família|Eiffel Tower|Big Ben|Colosseum|It is in Barcelona.
    H|What is the ratio of about 1.618 called?|Golden ratio|Silver ratio|Pi|Perfect fifth|It is about 1.618 and is often used in design.
    H|What did Post-it Notes come from?|A weak glue nobody needed|A new kind of paper|A school project|A printing mistake|The glue was made by accident at 3M.
    H|I speak without a mouth and hear without ears. What am I?|An echo|A radio|A book|A shadow|An echo repeats your voice.
    """
}
