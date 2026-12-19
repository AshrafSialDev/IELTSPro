typedef PracticeQuestion = ({
  String prompt,
  List<String> choices,
  int answer,
  String reason,
});

const readingText = '''When the public library in Northbridge opened a collection of household tools, its staff expected gardening equipment to attract the most attention. They were surprised when sewing machines became the first items to develop a waiting list.

To understand the demand, volunteers interviewed borrowers. Several were repairing clothes for the first time. Others already knew how to sew but had nowhere to keep a machine. Neither group needed equipment every week.

At first, all loans lasted seven days. After a survey, the library introduced a shorter weekend loan for sewing machines only. Borrowers can still book the full week. The library has yet to publish figures on how many garments have been repaired.''';

const readingQuestions = <PracticeQuestion>[
  (
    prompt: 'Which items first had a waiting list?',
    choices: ['Garden tools', 'Sewing machines', 'Books on repairs'],
    answer: 1,
    reason: 'The first paragraph contrasts the staff’s prediction with demand for sewing machines.',
  ),
  (
    prompt: 'Some borrowers had sewing experience but lacked storage space.',
    choices: ['True', 'False', 'Not given'],
    answer: 0,
    reason: 'Experienced borrowers reported having nowhere to keep a machine.',
  ),
  (
    prompt: 'The shorter loan has doubled the number of garments repaired.',
    choices: ['True', 'False', 'Not given'],
    answer: 2,
    reason:
        'No repair figures have been published. We cannot infer an increase.',
  ),
];

const listeningText =
    '''Thank you for booking a place on the harbour walk this Saturday. The walk used to start by the clock tower, but construction work means we’ll meet outside the maritime museum instead. Please arrive at nine fifteen so we can set off at nine thirty. Your ticket covers the ferry crossing. Lunch is available at the island café, but you’ll need to pay for it separately. Bring a jacket even if the weather looks fine.''';

const listeningQuestions = <PracticeQuestion>[
  (
    prompt: 'Where should visitors meet?',
    choices: [
      'At the clock tower',
      'At the ferry terminal',
      'Outside the maritime museum',
    ],
    answer: 2,
    reason: 'Construction work has changed the meeting point.',
  ),
  (
    prompt: 'When should visitors arrive?',
    choices: ['9:15', '9:30', '9:45'],
    answer: 0,
    reason: 'The group leaves at 9:30, fifteen minutes after the requested arrival time.',
  ),
  (
    prompt: 'What is included in the ticket?',
    choices: ['A jacket', 'The ferry crossing', 'Lunch'],
    answer: 1,
    reason: 'The guide says the ticket covers the crossing. Lunch costs extra.',
  ),
];

const writingTask =
    'Some people think that public libraries should only lend books. Others believe that they should lend useful items such as tools and musical instruments as well. Discuss both views and give your own opinion.';
