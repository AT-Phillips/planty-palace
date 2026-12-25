import 'package:flutter/widgets.dart';

import '../styles/thicket_icons.dart';
import '../widgets/symptom_drawing.dart';

/// Plant problems the app can explain by itself, offline.
///
/// General, widely agreed houseplant advice. [symptoms] start from what the
/// plant looks like; [pestsAndDiseases] are for when you know what it is.
class Problem {
  final String name;
  final IconData icon;

  /// The name, where there is only room for a few words.
  final String? short;

  /// For what can be seen on the plant itself.
  final Symptom? drawing;
  final String summary;

  /// Other words people search for.
  final String keywords;
  final List<(String, String)> sections;

  const Problem({
    required this.name,
    required this.icon,
    this.drawing,
    this.short,
    required this.summary,
    this.keywords = '',
    required this.sections,
  });

  bool matches(String query) {
    final text = '$name $summary $keywords'.toLowerCase();
    return query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .every(text.contains);
  }
}

const List<Problem> symptoms = [
  Problem(
    name: 'Yellow leaves',
    icon: ThicketIcons.diagnose,
    drawing: Symptom.yellow,
    summary: 'Usually too much water',
    keywords: 'yellowing overwatering underwatering nutrients',
    sections: [
      (
        'Soil wet, several leaves yellow: overwatering',
        'The most common cause. Stop watering until the top couple of inches '
            'are dry, and make sure the pot drains. If stems feel soft, slide '
            'the plant out and check the roots for rot.',
      ),
      (
        'Soil bone dry, edges crisp: underwatering',
        'Water slowly until it runs out of the bottom. If the soil has shrunk '
            'from the pot, stand it in a few inches of water for half an hour.',
      ),
      (
        'Only the oldest, lowest leaves: normal aging',
        'Plants drop old leaves. One or two at a time near the base, while '
            'new growth looks healthy, is nothing to fix.',
      ),
      (
        'Pale all over, slow growth: light or food',
        'Move it somewhere brighter, out of harsh sun. If it has not been fed '
            'in a year, feed it lightly during spring or summer.',
      ),
    ],
  ),
  Problem(
    name: 'Brown, crispy tips or edges',
    short: 'Crispy tips',
    icon: ThicketIcons.diagnose,
    drawing: Symptom.crispy,
    summary: 'Dry air, or uneven watering',
    keywords: 'brown tips crispy edges humidity burn salt',
    sections: [
      (
        'Dry air',
        'Common in heated rooms, especially on calatheas and ferns. Move it '
            'away from vents and radiators, group plants together, or run a '
            'small humidifier. Misting does little.',
      ),
      (
        'Soil drying out completely between waterings',
        'Check the soil more often and water thoroughly each time, instead of '
            'a splash here and there.',
      ),
      (
        'Fertilizer or tap-water salts',
        'A white crust on the soil is the giveaway. Run plenty of water '
            'through the pot, let it drain, and feed less.',
      ),
      (
        'The brown parts will not turn green again',
        'Trim them with clean scissors if they bother you. Judge your fix by '
            'the new leaves.',
      ),
    ],
  ),
  Problem(
    name: 'Drooping or wilting',
    short: 'Drooping',
    icon: ThicketIcons.diagnose,
    drawing: Symptom.drooping,
    summary: 'Check the soil before you water',
    keywords: 'droopy wilt limp sagging',
    sections: [
      (
        'Dry soil, light pot: thirsty',
        'Water thoroughly. Most plants stand back up within a day.',
      ),
      (
        'Wet soil, heavy pot: too much water',
        'Wet roots suffocate and stop drinking, so the plant wilts as if it '
            'were dry. Do not water. Let it dry out, and check for root rot '
            'if it does not recover.',
      ),
      (
        'Just moved or repotted: shock',
        'Keep it out of direct sun, water normally and give it a week or two.',
      ),
      (
        'Near a cold window or a hot vent',
        'Move it. Most houseplants like a steady 65 to 80°F.',
      ),
    ],
  ),
  Problem(
    name: 'Brown or black spots',
    short: 'Dark spots',
    icon: ThicketIcons.diagnose,
    drawing: Symptom.spots,
    summary: 'Leaf spot, sunburn, or pests',
    keywords: 'spots fungus bacteria sunburn lesions',
    sections: [
      (
        'Spots with a yellow ring, spreading: leaf spot disease',
        'Remove the marked leaves, keep water off the foliage, and give the '
            'plant more air. Keep it away from your others until it stops.',
      ),
      (
        'Bleached or tan patches facing the window: sunburn',
        'Move it back from the glass, or hang a sheer curtain. Damaged leaves '
            'will not heal, but new ones will be fine.',
      ),
      (
        'Soft, dark, wet patches: overwatering',
        'Let the soil dry and check the roots.',
      ),
      (
        'Tiny specks, or bumps that scrape off: pests',
        'Look under the leaves and in the joints for insects.',
      ),
    ],
  ),
  Problem(
    name: 'Curling leaves',
    short: 'Curling',
    icon: ThicketIcons.diagnose,
    drawing: Symptom.curling,
    summary: 'Often heat, thirst or dry air',
    keywords: 'curl curled rolling folded',
    sections: [
      (
        'Curling inward, dry soil: thirsty',
        'The plant is saving water. Water it thoroughly.',
      ),
      (
        'Curling on a hot, bright sill: too much heat or sun',
        'Move it a few feet back from the window.',
      ),
      (
        'New leaves twisted or sticky: pests',
        'Aphids and thrips feed on new growth. Check the undersides of the '
            'newest leaves.',
      ),
    ],
  ),
  Problem(
    name: 'Dropping leaves',
    short: 'Losing leaves',
    icon: ThicketIcons.diagnose,
    drawing: Symptom.dropping,
    summary: 'Usually a sudden change',
    keywords: 'leaf drop falling losing leaves',
    sections: [
      (
        'Just moved, bought or repotted',
        'Weeping figs and fiddle leaf figs are famous for this. Pick one good '
            'spot, stop moving it, and wait it out.',
      ),
      (
        'Cold draft or a big temperature swing',
        'Keep it away from doors, cold glass, vents and air conditioning.',
      ),
      (
        'Leaves yellow first, then fall',
        'That is a watering problem. Check whether the soil is soggy or bone '
            'dry, and correct it.',
      ),
    ],
  ),
  Problem(
    name: 'Leggy, stretched growth',
    short: 'Tall and thin',
    icon: ThicketIcons.diagnose,
    drawing: Symptom.leggy,
    summary: 'Not enough light',
    keywords: 'leggy stretched long stems leaning etiolated',
    sections: [
      (
        'What is happening',
        'Long gaps between leaves, and stems leaning toward the window, mean '
            'the plant is reaching for light.',
      ),
      (
        'What to do',
        'Move it closer to a window, or add a grow light. Turn the pot a '
            'quarter turn every week or two so it grows evenly.',
      ),
      (
        'Fixing the shape',
        'Stretched stems will not shrink. Cut them back just above a leaf '
            'joint and the plant will branch. Many cuttings root in water.',
      ),
    ],
  ),
  Problem(
    name: 'Soft, mushy stems',
    short: 'Mushy stems',
    icon: ThicketIcons.diagnose,
    drawing: Symptom.mushy,
    summary: 'Act today: this is rot',
    keywords: 'mushy soft rot stem base smell',
    sections: [
      (
        'What to do now',
        'Take the plant out of its pot. Cut away everything soft, brown or '
            'smelly with clean scissors, back to firm tissue. Repot in fresh, '
            'dry mix, in a pot with holes, and wait several days to water.',
      ),
      (
        'If the base is gone',
        'Take cuttings from any firm, healthy stems and root those instead.',
      ),
      (
        'Preventing it',
        'Always check that the soil is dry before watering, and never leave '
            'a pot standing in water.',
      ),
    ],
  ),
  Problem(
    name: 'Not growing',
    icon: ThicketIcons.diagnose,
    drawing: Symptom.stunted,
    summary: 'Season, light, or a full pot',
    keywords: 'stunted slow no new growth stalled',
    sections: [
      (
        'It is autumn or winter',
        'Most houseplants rest. Water less, skip feeding, and wait for spring.',
      ),
      (
        'It is spring or summer',
        'Try more light first. If roots are circling the pot, move it up one '
            'size. If neither applies, feed it lightly.',
      ),
    ],
  ),
];

const List<Problem> pestsAndDiseases = [
  Problem(
    name: 'Spider mites',
    icon: ThicketIcons.bug,
    summary: 'Fine webbing, dusty speckled leaves',
    keywords: 'webs webbing mites red spider',
    sections: [
      (
        'How to spot them',
        'Fine webbing between leaves and stems, and tiny pale speckles. Hold '
            'white paper under a leaf and tap it: moving dots are mites.',
      ),
      (
        'What to do',
        'Move the plant away from others. Rinse it well in the shower, '
            'especially under the leaves, then coat it in insecticidal soap '
            'or neem oil. Repeat weekly for at least three weeks.',
      ),
      ('Preventing them', 'They love hot, dry air. Wipe leaves now and then.'),
    ],
  ),
  Problem(
    name: 'Fungus gnats',
    icon: ThicketIcons.bug,
    summary: 'Little black flies around the soil',
    keywords: 'flies gnat small fly soil larvae',
    sections: [
      (
        'How to spot them',
        'Small dark flies that lift off when you touch the pot. The adults '
            'are only annoying; their larvae live in damp soil.',
      ),
      (
        'What to do',
        'Let the top two inches of soil dry out between waterings, which '
            'kills the larvae. Yellow sticky traps catch the adults. For a '
            'stubborn case, water with a BTI product (mosquito bits).',
      ),
      (
        'How long it takes',
        'Keep going for three to four weeks, so each new generation is caught.',
      ),
    ],
  ),
  Problem(
    name: 'Mealybugs',
    icon: ThicketIcons.bug,
    summary: 'White, cottony fluff in the joints',
    keywords: 'white cotton fuzzy fluff mealy',
    sections: [
      (
        'How to spot them',
        'White fluff where leaves meet stems, often with sticky residue.',
      ),
      (
        'What to do',
        'Isolate the plant. Dab each one with a cotton bud dipped in rubbing '
            'alcohol, then treat the whole plant with insecticidal soap. '
            'Check again every few days: they hide well.',
      ),
    ],
  ),
  Problem(
    name: 'Scale',
    icon: ThicketIcons.bug,
    summary: 'Brown bumps stuck to stems',
    keywords: 'bumps shell brown sticky honeydew',
    sections: [
      (
        'How to spot it',
        'Small brown or tan bumps on stems and leaf veins that do not move, '
            'and scrape off with a fingernail. Leaves may feel sticky.',
      ),
      (
        'What to do',
        'Isolate the plant, scrape the bumps off, and wipe stems with rubbing '
            'alcohol. Follow with neem oil or horticultural oil weekly, until '
            'no new ones appear.',
      ),
    ],
  ),
  Problem(
    name: 'Thrips',
    icon: ThicketIcons.bug,
    summary: 'Silvery streaks with black specks',
    keywords: 'silver streaks thin insects',
    sections: [
      (
        'How to spot them',
        'Silvery scarring dotted with tiny black specks, and slim insects a '
            'millimetre or two long.',
      ),
      (
        'What to do',
        'Isolate the plant and cut off the worst leaves. Rinse it, then treat '
            'with insecticidal soap or a spinosad spray, every week for a '
            'month. They spread fast, so check the neighbors.',
      ),
    ],
  ),
  Problem(
    name: 'Aphids',
    icon: ThicketIcons.bug,
    summary: 'Clusters of small bugs on new growth',
    keywords: 'greenfly green black clusters sticky',
    sections: [
      (
        'How to spot them',
        'Soft green, black or brown insects crowded on new shoots and buds, '
            'leaving a sticky film.',
      ),
      (
        'What to do',
        'Knock them off with a strong spray of water, then use insecticidal '
            'soap every few days until they are gone.',
      ),
    ],
  ),
  Problem(
    name: 'Whiteflies',
    icon: ThicketIcons.bug,
    summary: 'White specks that fly up when touched',
    keywords: 'white fly flies cloud',
    sections: [
      (
        'How to spot them',
        'A little cloud of white insects when you move the plant, and pale '
            'eggs under the leaves.',
      ),
      (
        'What to do',
        'Rinse the undersides of the leaves, hang yellow sticky traps, and '
            'use insecticidal soap weekly for several weeks.',
      ),
    ],
  ),
  Problem(
    name: 'Root rot',
    icon: ThicketIcons.water,
    summary: 'Wilting in wet soil, mushy roots',
    keywords: 'rot overwatering smell roots brown',
    sections: [
      (
        'How to spot it',
        'The plant wilts although the soil is wet, and may smell. Healthy '
            'roots are firm and pale; rotten ones are brown and mushy.',
      ),
      (
        'What to do',
        'Unpot it, cut off every mushy root with clean scissors, and repot in '
            'fresh, well-draining mix. Wait several days before watering.',
      ),
      (
        'Preventing it',
        'Use a pot with drainage holes and let the soil dry between waterings.',
      ),
    ],
  ),
  Problem(
    name: 'Powdery mildew',
    icon: ThicketIcons.diagnose,
    summary: 'White, dusty coating on leaves',
    keywords: 'white powder dust fungus mould mold gray grey',
    sections: [
      (
        'How to spot it',
        'White or gray powder on the leaves that you can rub off.',
      ),
      (
        'What to do',
        'Remove the worst leaves and give the plant space and moving air. '
            'Keep the foliage dry. A fungicide made for houseplants, or neem '
            'oil, helps stop it spreading.',
      ),
    ],
  ),
  Problem(
    name: 'Leaf spot',
    icon: ThicketIcons.diagnose,
    summary: 'Dark spots, often ringed in yellow',
    keywords: 'fungal bacterial brown black spots',
    sections: [
      (
        'How to spot it',
        'Round brown or black spots, often with a yellow edge, that grow and '
            'join up.',
      ),
      (
        'What to do',
        'Cut off affected leaves and bin them. Water the soil and not the '
            'leaves, and improve the air around the plant.',
      ),
    ],
  ),
  Problem(
    name: 'Mold on the soil',
    icon: ThicketIcons.fungus,
    summary: 'White fuzz, harmless to the plant',
    keywords: 'mold mould fuzz white soil surface fungus',
    sections: [
      (
        'What it means',
        'A harmless fungus living on damp soil. It is a sign that the surface '
            'stays wet for too long.',
      ),
      (
        'What to do',
        'Scrape it off, let the top of the soil dry between waterings, and '
            'move the plant somewhere brighter and airier.',
      ),
    ],
  ),
];
