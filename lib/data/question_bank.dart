import '../models/question.dart';

/// The 12 practice topics covered by the question bank.
const List<String> questionTopics = [
  'Education',
  'Family',
  'Friends',
  'Technology',
  'Travel',
  'Food',
  'Hobbies',
  'Work',
  'Environment',
  'Social Media',
  'Daily Life',
  'Future Plans',
];

/// Sample IELTS Speaking Part 1 questions: 5 per topic, 60 total.
const List<Question> questionBank = [
  // Education
  Question(id: 'q_edu_1', text: 'Do you prefer studying alone or with friends?', topic: 'Education'),
  Question(id: 'q_edu_2', text: 'What was your favourite subject at school?', topic: 'Education'),
  Question(id: 'q_edu_3', text: 'Do you think school uniforms are a good idea?', topic: 'Education'),
  Question(id: 'q_edu_4', text: 'What would you like to study in the future?', topic: 'Education'),
  Question(id: 'q_edu_5', text: 'Do you prefer online classes or traditional classrooms?', topic: 'Education'),

  // Family
  Question(id: 'q_fam_1', text: 'Who are you most like in your family?', topic: 'Family'),
  Question(id: 'q_fam_2', text: 'Do you spend a lot of time with your family?', topic: 'Family'),
  Question(id: 'q_fam_3', text: 'What do you usually do together on weekends?', topic: 'Family'),
  Question(id: 'q_fam_4', text: 'Are you close to your grandparents?', topic: 'Family'),
  Question(id: 'q_fam_5', text: 'Do you think family meals are important?', topic: 'Family'),

  // Friends
  Question(id: 'q_fri_1', text: 'How often do you meet your friends?', topic: 'Friends'),
  Question(id: 'q_fri_2', text: 'What qualities do you value most in a friend?', topic: 'Friends'),
  Question(id: 'q_fri_3', text: 'Have you kept in touch with old school friends?', topic: 'Friends'),
  Question(id: 'q_fri_4', text: 'Do you prefer making friends online or in person?', topic: 'Friends'),
  Question(id: 'q_fri_5', text: 'Who is your oldest friend, and how did you meet?', topic: 'Friends'),

  // Technology
  Question(id: 'q_tec_1', text: 'What electronic devices do you use every day?', topic: 'Technology'),
  Question(id: 'q_tec_2', text: 'Do you think technology has made our lives better?', topic: 'Technology'),
  Question(id: 'q_tec_3', text: 'How often do you check your phone?', topic: 'Technology'),
  Question(id: 'q_tec_4', text: 'What is the most useful app on your phone?', topic: 'Technology'),
  Question(id: 'q_tec_5', text: 'Do you enjoy trying out new gadgets?', topic: 'Technology'),

  // Travel
  Question(id: 'q_tra_1', text: 'Do you enjoy travelling by train or by car?', topic: 'Travel'),
  Question(id: 'q_tra_2', text: 'Have you ever been to another country?', topic: 'Travel'),
  Question(id: 'q_tra_3', text: 'Where would you like to travel in the future?', topic: 'Travel'),
  Question(id: 'q_tra_4', text: 'Do you prefer travelling alone or with others?', topic: 'Travel'),
  Question(id: 'q_tra_5', text: 'What is the best holiday you have ever had?', topic: 'Travel'),

  // Food
  Question(id: 'q_foo_1', text: 'What is your favourite traditional dish?', topic: 'Food'),
  Question(id: 'q_foo_2', text: 'Do you prefer eating at home or in restaurants?', topic: 'Food'),
  Question(id: 'q_foo_3', text: 'How often do you eat fast food?', topic: 'Food'),
  Question(id: 'q_foo_4', text: 'Can you cook? What can you make?', topic: 'Food'),
  Question(id: 'q_foo_5', text: 'Do you enjoy trying food from other countries?', topic: 'Food'),

  // Hobbies
  Question(id: 'q_hob_1', text: 'What do you usually do in your free time?', topic: 'Hobbies'),
  Question(id: 'q_hob_2', text: 'Do you have any hobbies you enjoy doing alone?', topic: 'Hobbies'),
  Question(id: 'q_hob_3', text: 'Have you taken up any new hobbies recently?', topic: 'Hobbies'),
  Question(id: 'q_hob_4', text: 'What hobby would you like to try in the future?', topic: 'Hobbies'),
  Question(id: 'q_hob_5', text: 'Do you think hobbies are important for a healthy life?', topic: 'Hobbies'),

  // Work
  Question(id: 'q_wor_1', text: 'What kind of work would you like to do?', topic: 'Work'),
  Question(id: 'q_wor_2', text: 'Do you prefer working in a team or alone?', topic: 'Work'),
  Question(id: 'q_wor_3', text: 'What is your dream job?', topic: 'Work'),
  Question(id: 'q_wor_4', text: 'Would you like to work from home?', topic: 'Work'),
  Question(id: 'q_wor_5', text: 'How important is salary when choosing a job?', topic: 'Work'),

  // Environment
  Question(id: 'q_env_1', text: 'Do you care about protecting the environment?', topic: 'Environment'),
  Question(id: 'q_env_2', text: 'What do you do to reduce waste in your daily life?', topic: 'Environment'),
  Question(id: 'q_env_3', text: 'Is pollution a problem in your city?', topic: 'Environment'),
  Question(id: 'q_env_4', text: 'Do you think people should use public transport more?', topic: 'Environment'),
  Question(id: 'q_env_5', text: 'What can young people do to help the environment?', topic: 'Environment'),

  // Social Media
  Question(id: 'q_soc_1', text: 'How much time do you spend on social media each day?', topic: 'Social Media'),
  Question(id: 'q_soc_2', text: 'What is your favourite social media platform?', topic: 'Social Media'),
  Question(id: 'q_soc_3', text: 'Do you think social media is good for young people?', topic: 'Social Media'),
  Question(id: 'q_soc_4', text: 'Have you ever made new friends through social media?', topic: 'Social Media'),
  Question(id: 'q_soc_5', text: 'Do you prefer sharing photos or videos online?', topic: 'Social Media'),

  // Daily Life
  Question(id: 'q_dai_1', text: 'Describe a typical day in your life.', topic: 'Daily Life'),
  Question(id: 'q_dai_2', text: 'What time do you usually get up in the morning?', topic: 'Daily Life'),
  Question(id: 'q_dai_3', text: 'Do you have a regular routine on weekends?', topic: 'Daily Life'),
  Question(id: 'q_dai_4', text: 'How do you usually get to work or school?', topic: 'Daily Life'),
  Question(id: 'q_dai_5', text: 'What do you do to relax in the evening?', topic: 'Daily Life'),

  // Future Plans
  Question(id: 'q_fut_1', text: 'What are your plans for next year?', topic: 'Future Plans'),
  Question(id: 'q_fut_2', text: 'Where do you see yourself in five years?', topic: 'Future Plans'),
  Question(id: 'q_fut_3', text: 'Do you plan to live in another country one day?', topic: 'Future Plans'),
  Question(id: 'q_fut_4', text: 'What is one goal you want to achieve this year?', topic: 'Future Plans'),
  Question(id: 'q_fut_5', text: 'Have you made any plans for the coming holiday?', topic: 'Future Plans'),
];
