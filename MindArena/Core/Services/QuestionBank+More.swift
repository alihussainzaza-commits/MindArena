//
//  QuestionBank+More.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 31/12/2026.
//

import Foundation

// More questions for each category, in the same format as QuestionBank:
// level | question | right answer | three wrong answers | why.
// They come after the first ones, so the ids players have already seen don't change.
extension QuestionBank {
    static let moreReasoning = """
    E|What comes next? 5, 10, 15, 20, ?|25|30|22|24|Add 5 each time.
    E|What comes next? 2, 4, 8, 16, ?|32|24|20|18|Double the number each time.
    E|What comes next? 50, 45, 40, 35, ?|30|25|32|33|Subtract 5 each time.
    E|What comes next? 1, 3, 5, 7, ?|9|8|10|11|These are the odd numbers.
    E|What comes next? 100, 90, 80, 70, ?|60|50|65|75|Subtract 10 each time.
    E|What comes next? B, D, F, H, ?|J|I|K|L|Skip one letter each time.
    E|What comes next? Monday, Wednesday, Friday, ?|Sunday|Saturday|Thursday|Tuesday|Skip one day each time.
    E|What comes next? January, March, May, ?|July|June|August|April|Skip one month each time.
    E|What comes next? 3, 6, 9, 12, ?|15|14|16|18|Add 3 each time.
    E|What comes next? 9, 8, 7, 6, ?|5|4|3|10|Count down by one.
    E|What comes next? 11, 22, 33, 44, ?|55|54|66|45|Add 11 each time.
    E|Which one doesn't belong: dog, cat, chair, rabbit?|Chair|Dog|Cat|Rabbit|A chair isn't an animal.
    E|Which shape doesn't belong: square, triangle, circle, rectangle?|Circle|Square|Triangle|Rectangle|A circle has no straight sides.
    E|Which one doesn't belong: red, blue, green, table?|Table|Red|Blue|Green|The others are colours.
    E|Which one doesn't belong: car, bus, train, apple?|Apple|Car|Bus|Train|The others are ways to travel.
    E|Which one doesn't belong: piano, guitar, violin, hammer?|Hammer|Piano|Guitar|Violin|A hammer is a tool, not an instrument.
    E|Cat is to kitten as dog is to…|Puppy|Cub|Calf|Foal|A young dog is a puppy.
    E|Day is to night as summer is to…|Winter|Spring|Sun|Holiday|They are opposites.
    E|Pen is to write as knife is to…|Cut|Cook|Fork|Sharp|You use a knife to cut.
    E|Fish is to water as bird is to…|Air|Nest|Tree|Feather|A fish swims in water and a bird flies in the air.
    E|Eye is to see as ear is to…|Hear|Sound|Head|Music|You hear with your ears.
    E|If yesterday was Friday, what day is tomorrow?|Sunday|Saturday|Monday|Thursday|Today is Saturday, so tomorrow is Sunday.
    E|What is 7 + 8?|15|14|16|13|7 + 8 = 15.
    E|What is 9 × 3?|27|24|21|30|Three nines make 27.
    E|What is double 25?|50|45|55|60|25 + 25 = 50.
    E|What is 6 + 6 + 6?|18|16|12|24|Three sixes make 18.
    E|What is 100 − 37?|63|73|67|53|100 − 37 = 63.
    E|How many legs do three dogs have?|12|9|10|16|Each dog has 4 legs, and 3 × 4 = 12.
    E|How many sides does a hexagon have?|6|5|7|8|Hex means six.
    E|Sam has 5 apples and gives away 2. How many are left?|3|2|4|7|5 − 2 = 3.
    E|Which number is the largest: 0.9, 0.45, 0.09 or 0.5?|0.9|0.45|0.09|0.5|0.9 is nine tenths.
    E|Which month has the fewest days?|February|April|June|November|February has 28 days, or 29 in a leap year.
    E|Anna is older than Ben. Ben is older than Carl. Who is the oldest?|Anna|Ben|Carl|You can't tell|The order is Anna, Ben, Carl.
    E|A box is heavier than a ball. The ball is heavier than a feather. What is the lightest?|The feather|The ball|The box|You can't tell|The box, then the ball, then the feather.
    E|How many minutes are in half an hour?|30|15|45|60|An hour has 60 minutes.
    M|What comes next? 1, 4, 9, 16, 25, ?|36|30|35|49|These are square numbers, and 6² = 36.
    M|What comes next? 1, 1, 2, 3, 5, 8, ?|13|11|12|16|Add the two numbers before.
    M|What comes next? 2, 6, 18, 54, ?|162|108|72|216|Multiply by 3 each time.
    M|What comes next? 96, 48, 24, 12, ?|6|4|8|2|Halve the number each time.
    M|What comes next? 3, 7, 11, 15, ?|19|18|20|21|Add 4 each time.
    M|What comes next? 1, 3, 6, 10, 15, ?|21|20|18|25|Add 2, 3, 4, 5, then 6.
    M|What comes next? A, D, G, J, ?|M|K|L|N|Skip two letters each time.
    M|What comes next? AZ, BY, CX, ?|DW|DV|EW|DX|The first letter goes forward and the second goes back.
    M|What comes next? 10, 13, 12, 15, 14, ?|17|16|13|18|Add 3, then subtract 1.
    M|What comes next? 5, 6, 8, 11, 15, ?|20|19|21|18|Add 1, 2, 3, 4, then 5.
    M|What comes next? 20, 17, 14, 11, ?|8|7|9|10|Subtract 3 each time.
    M|Which number is missing? 4, 9, ?, 19, 24|14|13|15|16|Add 5 each time.
    M|What is 25% of 80?|20|25|16|40|A quarter of 80 is 20.
    M|What is 3/4 of 60?|45|40|30|50|A quarter is 15, and 3 × 15 = 45.
    M|What is 20% of 150?|30|20|25|35|10% is 15, so 20% is 30.
    M|A pizza is cut into 8 slices. You eat 3. What fraction is left?|5/8|3/8|1/2|3/5|8 − 3 = 5 slices out of 8.
    M|What is the next prime number after 13?|17|15|19|14|14, 15 and 16 can be divided, 17 can't.
    M|A car uses 6 litres for 100 km. How much does it need for 250 km?|15 litres|12 litres|18 litres|25 litres|2.5 × 6 = 15.
    M|It is 10:45. What time will it be in 50 minutes?|11:35|11:25|11:45|11:15|15 minutes to 11:00, then 35 more.
    M|You face east and turn left. Where are you facing?|North|South|West|East|Left of east is north.
    M|You face south and turn around. Where are you facing?|North|East|West|South|Turning around is half a turn.
    M|Mia is 4 years older than Leo. In 5 years Leo will be 12. How old is Mia now?|11|12|16|9|Leo is 7 now, so Mia is 11.
    M|Doctor is to hospital as teacher is to…|School|Book|Student|Lesson|A teacher works in a school.
    M|Painter is to brush as writer is to…|Pen|Book|Paper|Story|It is the tool a writer uses.
    M|Hot is to cold as up is to…|Down|Over|High|Top|They are opposites.
    M|Leaf is to tree as petal is to…|Flower|Stem|Garden|Bee|A petal is part of a flower.
    M|Chapter is to book as scene is to…|Play|Actor|Stage|Ticket|A play is made of scenes.
    M|Some cats are black. All black things are dark. Which must be true?|Some cats are dark|All cats are dark|No cats are dark|All dark things are cats|The black cats are dark.
    M|All squares are rectangles. Is every rectangle a square?|No, not always|Yes, always|Only big ones|Only in maths class|A rectangle can have two long and two short sides.
    M|A farmer has 17 sheep. All but 9 run away. How many are left?|9|8|17|0|All but 9 means 9 stay.
    M|How many months have 28 days?|All 12|1|2|6|Every month has at least 28 days.
    M|If 4 workers build a wall in 6 days, how long do 8 workers need?|3 days|12 days|6 days|2 days|Twice as many workers need half the time.
    M|What is the average of 4, 8 and 12?|8|6|10|12|24 ÷ 3 = 8.
    M|A rectangle is 6 cm long and 4 cm wide. What is its area?|24 cm²|20 cm²|10 cm²|48 cm²|6 × 4 = 24.
    M|A rectangle is 7 cm long and 3 cm wide. What is its perimeter?|20 cm|21 cm|10 cm|14 cm|7 + 3 + 7 + 3 = 20.
    M|How many edges does a cube have?|12|8|6|10|4 on top, 4 at the bottom and 4 going up.
    M|How many faces does a cube have?|6|4|8|12|Like a dice.
    M|What is 12 × 12?|144|124|132|154|12 × 12 = 144.
    M|What is 1/2 + 1/4?|3/4|2/6|1/6|2/4|2/4 + 1/4 = 3/4.
    M|Which is bigger, 3/5 or 2/3?|2/3|3/5|They are equal|You can't tell|2/3 is about 0.67 and 3/5 is 0.6.
    M|In a race you pass the person in second place. What place are you in?|Second|First|Third|Last|You take their place.
    M|A code turns ABC into 123. What does it turn CAB into?|312|321|213|132|C is 3, A is 1 and B is 2.
    M|Which word uses exactly the letters of TEAM?|Meat|Meal|Mean|Melt|M, E, A and T, in a new order.
    M|A dozen eggs cost 3. How much does one egg cost?|0.25|0.30|0.20|0.50|3 ÷ 12 = 0.25.
    M|Which number can be divided by both 3 and 4?|24|18|20|30|24 ÷ 3 = 8 and 24 ÷ 4 = 6.
    M|What is the angle between the hands of a clock at 6:00?|180°|90°|150°|360°|The hands point in opposite directions.
    M|What is the sum of the angles in a triangle?|180°|360°|90°|270°|This is true for every flat triangle.
    M|A bus has 30 people. 12 get off and 7 get on. How many are on the bus?|25|19|23|35|30 − 12 + 7 = 25.
    M|Jo has twice as many marbles as Kim. Together they have 18. How many does Jo have?|12|9|6|14|Kim has 6 and Jo has 12.
    M|What is the missing number? 2 × ? = 3 × 8|12|10|14|16|3 × 8 = 24, and 24 ÷ 2 = 12.
    H|What comes next? 1, 3, 7, 15, 31, ?|63|62|47|64|Double the number and add 1.
    H|What comes next? 1, 2, 6, 15, 31, ?|56|47|62|52|Add 1, 4, 9, 16, then 25.
    H|What comes next? 3, 4, 7, 11, 18, ?|29|25|27|32|Add the two numbers before.
    H|What comes next? 2, 12, 30, 56, ?|90|80|86|72|These are 1×2, 3×4, 5×6, 7×8, then 9×10.
    H|What comes next? 4, 6, 9, 13.5, ?|20.25|18|17.5|22|Multiply by 1.5 each time.
    H|What comes next? J, F, M, A, M, J, ?|J|A|S|D|They are the first letters of the months, so July is next.
    H|What comes next? O, T, T, F, F, S, S, ?|E|N|T|O|One, two, three… and eight starts with E.
    H|What comes next? 1, 11, 21, 1211, ?|111221|1221|2111|11121|Each one describes the one before: one 1, one 2, two 1s.
    H|What comes next? Z, W, T, Q, ?|N|O|M|P|Go back three letters each time.
    H|What comes next? 121, 144, 169, ?|196|186|181|225|These are 11², 12², 13², then 14².
    H|A father is 4 times as old as his son. In 20 years he will be twice as old. How old is the son now?|10|5|15|20|40 + 20 = 60, which is twice 10 + 20 = 30.
    H|A snail climbs 3 m up a 10 m wall each day and slips 2 m each night. On which day does it reach the top?|Day 8|Day 10|Day 7|Day 5|After 7 days it is at 7 m, and on day 8 it climbs the last 3 m.
    H|How many handshakes happen when 6 people each shake hands once with everyone else?|15|30|12|36|6 × 5 ÷ 2 = 15.
    H|How many different ways can 3 books be put in a row?|6|3|9|12|3 × 2 × 1 = 6.
    H|You flip a fair coin 3 times. What is the chance of 3 heads?|1 in 8|1 in 3|1 in 6|1 in 4|½ × ½ × ½ = ⅛.
    H|A drawer has 10 black and 10 white socks. How many must you take without looking to be sure of a pair?|3|2|11|21|With 3 socks, two must be the same colour.
    H|A price rises by 10% and then falls by 10%. Compared with the start, it is…|1% lower|The same|1% higher|10% lower|1.1 × 0.9 = 0.99.
    H|What is 0.1 + 0.2 × 3?|0.7|0.9|0.6|0.5|Multiply first: 0.2 × 3 = 0.6, then add 0.1.
    H|What is 2 to the power of 10?|1,024|1,000|512|2,048|2¹⁰ = 1,024.
    H|What is the angle between the hands of a clock at 3:30?|75°|90°|60°|105°|The hour hand has moved 15° past the 3, so 90 − 15 = 75.
    H|It takes 1 minute to cut a log into 2 pieces. How long does it take to cut it into 4 pieces?|3 minutes|4 minutes|2 minutes|8 minutes|4 pieces need only 3 cuts.
    H|Some A are B. All B are C. Which must be true?|Some A are C|All A are C|All C are A|No A are C|The A that are B are also C.
    H|All bloops are razzies and all razzies are lazzies. So all bloops are…|Lazzies|Not lazzies|Only some lazzies|Nothing can be said|Bloops are inside razzies, which are inside lazzies.
    H|A is the brother of B. B is the sister of C. C is the son of D. How is A related to D?|Son|Daughter|Brother|Father|A is one of D's children and a boy.
    H|How many diagonals does a hexagon have?|9|6|12|8|6 × 3 ÷ 2 = 9.
    H|A train leaves at 9:40 and arrives at 13:15. How long is the trip?|3 h 35 min|3 h 25 min|4 h 35 min|3 h 45 min|9:40 to 13:40 is 4 hours, minus 25 minutes.
    H|What is the smallest number that can be divided by 2, 3, 4, 5 and 6?|60|30|120|90|The least common multiple is 60.
    H|Which number is both a square and a cube?|64|16|27|36|64 = 8² = 4³.
    H|A shop sells 3 for the price of 2. Each item costs 6. How much do 9 items cost?|36|54|48|42|9 items are 3 groups, each paid as 2 × 6 = 12.
    H|What is 15% of 15% of 400?|9|60|15|36|15% of 400 is 60, and 15% of 60 is 9.
    H|Two trains 300 km apart drive towards each other at 70 and 80 km/h. When do they meet?|After 2 hours|After 3 hours|After 1.5 hours|After 4 hours|Together they cover 150 km an hour.
    H|Ali beats Ben, Ben beats Cy, Dee beats Ali, and Cy beats Eva. Who came last?|Eva|Cy|Ben|Dee|The order is Dee, Ali, Ben, Cy, Eva.
    H|3 becomes 10 and 5 becomes 26. What does 7 become?|50|49|36|42|Square the number and add 1.
    H|Which is the odd one out: 2, 3, 5, 9, 11?|9|2|3|11|All the others are prime numbers.
    H|A cube is painted red and cut into 27 small cubes. How many have no red face?|1|0|8|6|Only the one in the very middle.
    H|A painted cube is cut into 27 small cubes. How many have three painted faces?|8|6|12|4|The 8 corners.
    H|How many squares are on a chessboard, counting every size?|204|64|100|196|1² + 2² + … + 8² = 204.
    H|You write every number from 1 to 20. How many times do you write the digit 1?|12|11|10|2|Once in 1, 10 and 12 to 19, and twice in 11.
    """

    static let moreGeneral = """
    E|What is the capital of Japan?|Tokyo|Kyoto|Osaka|Seoul|Tokyo is one of the biggest cities in the world.
    E|What is the capital of Italy?|Rome|Milan|Venice|Naples|Rome is called the Eternal City.
    E|What is the capital of Saudi Arabia?|Riyadh|Jeddah|Mecca|Dammam|Riyadh is the largest city in Saudi Arabia.
    E|What is the capital of Egypt?|Cairo|Alexandria|Luxor|Giza|Cairo is on the river Nile.
    E|What is the capital of the United Kingdom?|London|Manchester|Edinburgh|Liverpool|London is on the river Thames.
    E|What is the capital of Spain?|Madrid|Barcelona|Seville|Valencia|Madrid is in the middle of Spain.
    E|Which planet is known as the Red Planet?|Mars|Jupiter|Venus|Saturn|Rust in its soil makes it look red.
    E|Which planet has the biggest rings?|Saturn|Mars|Earth|Mercury|Its rings are made of ice and rock.
    E|What is the largest planet in our solar system?|Jupiter|Saturn|Neptune|Earth|More than 1,300 Earths could fit inside it.
    E|How many continents are there?|7|5|6|8|Africa, Antarctica, Asia, Australia, Europe and the two Americas.
    E|What is the largest ocean?|Pacific Ocean|Atlantic Ocean|Indian Ocean|Arctic Ocean|It covers about a third of the Earth.
    E|What do plants need from the Sun to make food?|Light|Sand|Wind|Snow|Plants use sunlight in photosynthesis.
    E|How many legs does a spider have?|8|6|10|4|Insects have 6 legs, but spiders have 8.
    E|How many legs does an insect have?|6|8|4|10|Insects have three pairs of legs.
    E|What is the fastest land animal?|Cheetah|Lion|Horse|Gazelle|It can run at more than 100 km/h.
    E|What is a baby kangaroo called?|Joey|Cub|Kid|Calf|It lives in its mother's pouch.
    E|Which animal is called the king of the jungle?|Lion|Tiger|Elephant|Gorilla|Even though lions live mostly on grasslands.
    E|At what temperature does water boil at sea level?|100 °C|90 °C|50 °C|212 °C|That is the same as 212 °F.
    E|Which is the tallest animal?|Giraffe|Elephant|Camel|Horse|A giraffe can be over 5 metres tall.
    E|What do caterpillars turn into?|Butterflies|Bees|Spiders|Beetles|They change inside a chrysalis.
    E|Which sense do you use your nose for?|Smell|Sight|Taste|Hearing|The nose can tell apart thousands of smells.
    E|In which country are the pyramids of Giza?|Egypt|Mexico|Greece|Iraq|They are near Cairo.
    E|In which city is the Eiffel Tower?|Paris|Rome|Berlin|Madrid|It was built for a world fair in 1889.
    E|What colour are emeralds?|Green|Red|Blue|Yellow|Emeralds are green gemstones.
    E|What is the main language of Brazil?|Portuguese|Spanish|English|French|Brazil was once a Portuguese colony.
    E|Which instrument measures temperature?|Thermometer|Barometer|Ruler|Compass|Thermo means heat.
    E|Which is the largest country by area?|Russia|Canada|China|USA|It covers about 17 million km².
    E|In which country is the Great Barrier Reef?|Australia|Brazil|India|Mexico|It is the largest coral reef system in the world.
    E|Which organ do you breathe with?|Lungs|Heart|Kidneys|Stomach|They take oxygen from the air.
    E|Which part of a plant takes in water from the soil?|Roots|Leaves|Flowers|Seeds|Roots also hold the plant in place.
    E|Which country is shaped like a boot?|Italy|Greece|Portugal|Chile|You can see it on any map of Europe.
    M|What is the capital of Turkey?|Ankara|Istanbul|Izmir|Antalya|Istanbul is bigger, but Ankara is the capital.
    M|What is the capital of Brazil?|Brasília|Rio de Janeiro|São Paulo|Salvador|It was built as a new capital in 1960.
    M|What is the capital of Kuwait?|Kuwait City|Doha|Muscat|Manama|The city and the country share a name.
    M|What is the capital of Oman?|Muscat|Salalah|Sohar|Abu Dhabi|Muscat is on the Gulf of Oman.
    M|What is the capital of the United Arab Emirates?|Abu Dhabi|Dubai|Sharjah|Ajman|Dubai is bigger, but Abu Dhabi is the capital.
    M|What is the capital of Qatar?|Doha|Al Wakrah|Manama|Riyadh|Most of Qatar's people live in and around Doha.
    M|What is the capital of Germany?|Berlin|Munich|Frankfurt|Hamburg|Berlin became the capital again in 1990.
    M|What is the capital of Morocco?|Rabat|Casablanca|Marrakesh|Fez|Casablanca is bigger, but Rabat is the capital.
    M|What is the capital of South Korea?|Seoul|Busan|Incheon|Pyongyang|Pyongyang is the capital of North Korea.
    M|What is the capital of India?|New Delhi|Mumbai|Kolkata|Bangalore|New Delhi is part of the city of Delhi.
    M|What is the capital of Argentina?|Buenos Aires|Córdoba|Rosario|Santiago|Santiago is the capital of Chile.
    M|What is the capital of Kenya?|Nairobi|Mombasa|Kampala|Addis Ababa|Nairobi is in the south of Kenya.
    M|Which is the longest river in the world?|Nile|Amazon|Yangtze|Mississippi|The Nile is about 6,650 km long, though some say the Amazon is longer.
    M|Which is the highest mountain in the world?|Mount Everest|K2|Kilimanjaro|Mont Blanc|It is 8,849 metres high.
    M|On which continent is the Amazon rainforest?|South America|Africa|Asia|North America|Most of it is in Brazil.
    M|Which country has the most people?|India|China|USA|Indonesia|India passed China in 2023.
    M|What is the largest island in the world?|Greenland|Australia|Borneo|Madagascar|Australia counts as a continent.
    M|Which planet is the hottest?|Venus|Mercury|Mars|Jupiter|Its thick clouds trap heat, so it is hotter than Mercury.
    M|What is the largest organ of the human body?|Skin|Liver|Heart|Brain|An adult's skin weighs several kilograms.
    M|How many teeth does an adult usually have?|32|28|30|36|That includes the four wisdom teeth.
    M|What is the chemical formula for water?|H₂O|CO₂|O₂|HO|Two hydrogen atoms and one oxygen atom.
    M|What is the chemical symbol for iron?|Fe|Ir|In|I|It comes from the Latin word ferrum.
    M|What is the chemical symbol for sodium?|Na|So|Sd|S|It comes from the Latin word natrium.
    M|What is the chemical symbol for silver?|Ag|Si|Sv|Au|It comes from the Latin word argentum.
    M|Which force keeps us on the ground?|Gravity|Magnetism|Friction|Electricity|Earth's mass pulls everything towards it.
    M|Roughly how fast does sound travel in air?|343 m/s|34 m/s|3,430 m/s|34,300 m/s|That is at about 20 °C.
    M|Which vitamin does the skin make in sunlight?|Vitamin D|Vitamin C|Vitamin A|Vitamin B12|It helps keep bones strong.
    M|Which is the largest land animal?|African elephant|Rhinoceros|Hippopotamus|Giraffe|It can weigh over 6 tonnes.
    M|How many hearts does an octopus have?|3|1|2|8|Two pump blood to the gills and one to the body.
    M|Which bird is a symbol of peace?|Dove|Eagle|Crow|Parrot|It is often shown with an olive branch.
    M|Which of these mammals can really fly?|Bat|Flying squirrel|Penguin|Ostrich|Flying squirrels only glide.
    M|Who was the first person to walk on the Moon?|Neil Armstrong|Buzz Aldrin|Yuri Gagarin|John Glenn|He stepped onto the Moon in July 1969.
    M|Who was the first person in space?|Yuri Gagarin|Neil Armstrong|Alan Shepard|Valentina Tereshkova|He went round the Earth in April 1961.
    M|Who developed the theory of relativity?|Albert Einstein|Isaac Newton|Galileo Galilei|Nikola Tesla|He published special relativity in 1905.
    M|Who discovered penicillin?|Alexander Fleming|Louis Pasteur|Marie Curie|Edward Jenner|He saw mould killing bacteria in 1928.
    M|Who wrote the Harry Potter books?|J. K. Rowling|Roald Dahl|C. S. Lewis|J. R. R. Tolkien|The first book came out in 1997.
    M|Which people built Machu Picchu?|The Inca|The Maya|The Aztecs|The Romans|It is high in the Andes in Peru.
    M|In which city is the Colosseum?|Rome|Athens|Paris|Istanbul|It held about 50,000 people.
    M|How many sides does a stop sign have?|8|6|5|10|It is an octagon.
    M|How many players of one team are on a basketball court?|5|6|7|11|Each team has five players on the court.
    M|How often are the Summer Olympic Games held?|Every 4 years|Every 2 years|Every year|Every 5 years|The Winter Games are held between them.
    M|Which language has the most native speakers?|Mandarin Chinese|English|Spanish|Hindi|More than 900 million people grow up speaking it.
    M|What is the currency of the United Kingdom?|Pound sterling|Euro|Dollar|Franc|Its symbol is £.
    M|What is the currency of Bahrain?|Bahraini dinar|Riyal|Dirham|Pound|It is one of the most valuable currencies in the world.
    M|Which metal is liquid at room temperature?|Mercury|Iron|Aluminium|Copper|It melts at about −39 °C.
    M|How many planets are in our solar system?|8|9|7|10|Pluto was called a dwarf planet in 2006.
    M|What does a seismograph measure?|Earthquakes|Wind speed|Rainfall|Temperature|It records how the ground shakes.
    M|What is the largest bone in the human body?|Femur|Tibia|Skull|Humerus|It is the thigh bone.
    M|Which sea is so salty that people float easily?|Dead Sea|Red Sea|Black Sea|North Sea|It is almost ten times saltier than the ocean.
    M|Which is the largest lake in Africa?|Lake Victoria|Lake Chad|Lake Tanganyika|Lake Malawi|It is shared by Uganda, Kenya and Tanzania.
    M|In which city is the statue of Christ the Redeemer?|Rio de Janeiro|Lisbon|Buenos Aires|Mexico City|It stands on Corcovado mountain.
    M|Which is the longest wall in the world?|Great Wall of China|Hadrian's Wall|Berlin Wall|Walls of Constantinople|All its parts add up to over 20,000 km.
    M|What does a red blood cell carry around the body?|Oxygen|Insulin|Fat|Calcium|The haemoglobin in it holds the oxygen.
    M|What is the pH of pure water?|7|0|14|1|Pure water is neutral.
    M|What is the closest star to Earth?|The Sun|Sirius|Polaris|Proxima Centauri|The Sun is a star, and Proxima Centauri is the next closest.
    H|What is the capital of New Zealand?|Wellington|Auckland|Christchurch|Queenstown|Auckland is bigger, but Wellington is the capital.
    H|What is the capital of Switzerland?|Bern|Zurich|Geneva|Basel|Bern is called the federal city.
    H|What is the capital of Nigeria?|Abuja|Lagos|Kano|Ibadan|Abuja replaced Lagos as the capital in 1991.
    H|What is the capital of Pakistan?|Islamabad|Karachi|Lahore|Peshawar|Islamabad was built in the 1960s.
    H|What is the capital of Vietnam?|Hanoi|Ho Chi Minh City|Da Nang|Hue|Hanoi is in the north of Vietnam.
    H|Which country has the most islands?|Sweden|Indonesia|Philippines|Japan|Sweden has more than 200,000 islands.
    H|Which gas is most of the Sun made of?|Hydrogen|Helium|Oxygen|Carbon|It is about three quarters of the Sun's mass.
    H|What is absolute zero in Celsius?|−273.15 °C|−100 °C|0 °C|−459.67 °C|It is 0 kelvin, the coldest possible temperature.
    H|Roughly how fast does light travel?|300,000 km/s|30,000 km/s|3,000 km/s|3,000,000 km/s|Light could go round the Earth about 7.5 times in a second.
    H|Which scientist wrote the three laws of motion?|Isaac Newton|Galileo Galilei|Johannes Kepler|Albert Einstein|He published them in 1687.
    H|Which planet has the most known moons?|Saturn|Jupiter|Uranus|Neptune|It has far more known moons than any other planet.
    H|Which blood type can be given to almost anyone?|O negative|AB positive|A positive|B negative|It is called the universal donor.
    H|In which year did World War II end?|1945|1944|1939|1950|It ended in Europe in May and in Asia in September 1945.
    H|In which year did World War I begin?|1914|1918|1912|1905|It lasted until 1918.
    H|Who was the first President of the United States?|George Washington|Abraham Lincoln|Thomas Jefferson|John Adams|He served from 1789 to 1797.
    H|Which empire was founded by Genghis Khan?|Mongol Empire|Ottoman Empire|Roman Empire|Persian Empire|It became the largest land empire in history.
    H|Who painted the ceiling of the Sistine Chapel?|Michelangelo|Leonardo da Vinci|Raphael|Donatello|He worked on it from 1508 to 1512.
    H|In which city were the first modern Olympic Games held, in 1896?|Athens|Paris|London|Rome|Greece was home to the ancient Games too.
    H|Which instrument did Galileo improve to study the sky?|Telescope|Microscope|Compass|Barometer|He saw the moons of Jupiter in 1610.
    H|What is the largest moon of Saturn?|Titan|Europa|Ganymede|Io|It has a thick atmosphere.
    H|What is the largest moon in the solar system?|Ganymede|Titan|Europa|The Moon|It goes round Jupiter and is bigger than Mercury.
    H|What is the most common element in Earth's crust?|Oxygen|Iron|Silicon|Aluminium|It makes up about 46% of the crust.
    H|What is the main gas in the air of Mars?|Carbon dioxide|Oxygen|Nitrogen|Methane|It is about 95% of the air there.
    H|In which ocean is the Bermuda Triangle?|Atlantic Ocean|Pacific Ocean|Indian Ocean|Arctic Ocean|It is between Miami, Bermuda and Puerto Rico.
    H|How many time zones does Russia have?|11|9|7|13|It stretches across most of northern Asia.
    H|Which country has the longest coastline?|Canada|Australia|Russia|Norway|It has more than 200,000 km of coast.
    H|Which organ makes insulin?|Pancreas|Liver|Kidney|Stomach|Insulin controls the sugar in the blood.
    H|How many chromosomes does a human cell usually have?|46|23|44|48|23 pairs, one set from each parent.
    H|Which country invented paper?|China|Egypt|Greece|India|It was made there about 2,000 years ago.
    H|Who wrote the Muqaddimah, a famous book about history?|Ibn Khaldun|Ibn Sina|Al-Khwarizmi|Ibn Battuta|He wrote it in 1377.
    H|Whose name gave us the word "algorithm"?|Al-Khwarizmi|Ibn Sina|Al-Biruni|Ibn Rushd|He worked in Baghdad in the 9th century.
    H|Which traveller wrote about his journeys across Africa and Asia in the 1300s?|Ibn Battuta|Marco Polo|Zheng He|Vasco da Gama|He travelled for almost 30 years.
    H|What is the study of earthquakes called?|Seismology|Meteorology|Volcanology|Astronomy|Seismos is Greek for shaking.
    H|What is the SI unit of force?|Newton|Joule|Watt|Pascal|It is named after Isaac Newton.
    H|What is the SI unit of energy?|Joule|Newton|Watt|Volt|It is named after James Joule.
    H|What is the smallest bone in the human body?|Stapes|Femur|Rib|Kneecap|It is in the middle ear.
    """
}
