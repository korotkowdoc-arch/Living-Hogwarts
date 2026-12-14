-- Living Hogwarts content source v1. Only custom LH_* missions and stats.
-- No native writes are possible until the corresponding cooked quest and its two stats exist.
local P={}
P.quests={
  {id='lh_restoration',title='Следы времени',giver='lh_caretaker',kind='repair_offer',
    intro='Замок пережил немало зим. Если заметишь разбитую вещь, попробуй восстановить её. Не всё требует молотка и гвоздей.',
    objective='Восстановите повреждённый предмет с помощью Репаро.',
    success='Вот так гораздо лучше. Старая вещь ещё послужит школе.',
    unavailable='Похоже, сейчас поблизости нет подходящей работы. Возвращайся позже.',
    outcome={kind='repair_job_done'}},
  {id='lh_sanctuary',title='Забота о живых',giver='lh_keeper',kind='care_offer',
    intro='Каждому существу нужно немного внимания. Покорми и вычеши одного и того же обитателя вивария.',
    objective='Покормите и вычешите выбранное существо.',
    success='Отлично. Оно выглядит куда спокойнее.',
    unavailable='Сейчас не вижу подходящего существа. Проверь виварий.',
    outcome={kind='care_job_done'}},
  {id='lh_potions',title='Работа аптекаря',giver='lh_apothecary',kind='contract_offer',subject='potions',
    intro='Мне нужен помощник, который умеет обращаться с котлом. Приготовь два разных зелья. Качество важнее спешки.',
    objective='Приготовьте два разных зелья.',
    success='Прекрасная работа. Видно, что ты умеешь обращаться с ингредиентами.',
    unavailable='Сегодня заказ уже взят или недоступен.',
    outcome={kind='contract_done',subject='potions'}},
  {id='lh_herbology',title='Зелёные пальцы',giver='lh_gardener',kind='contract_offer',subject='herbology',
    intro='В теплице всегда найдётся работа. Вырасти и собери урожай двух разных растений.',
    objective='Получите урожай двух разных растений.',
    success='Отличный урожай. Растения ценят терпение.',
    unavailable='Сегодня работа в теплице уже распределена.',
    outcome={kind='contract_done',subject='herbology'}},
  {id='lh_foraging',title='По тропам долины',giver='lh_apothecary',kind='contract_offer',subject='forage',
    intro='Запасы ингредиентов почти иссякли. Собери три разных ингредиента в окрестностях, пока гуляешь по долине.',
    objective='Соберите три разных ингредиента в мире.',
    success='Спасибо. Теперь можно снова заняться заказами.',
    unavailable='Другой заказ уже в работе или сегодня недоступен.',
    outcome={kind='contract_done',subject='forage'}},
  {id='lh_expedition',title='За пределами замка',giver='lh_explorer',kind='field_offer',
    intro='Есть интересное место неподалёку. Доберись до ориентира обычным путём и осмотрись на месте.',
    objective='Доберитесь до выбранного ориентира и осмотрите окрестности.',
    success='Хорошо. Знакомство с местностью важнее быстрого путешествия.',
    unavailable='Подходящего маршрута сейчас нет, либо у тебя уже есть поручение.',
    outcome={kind='field_done'}},
  {id='lh_study_together',title='После занятий',giver='lh_study_friend',kind='meeting_plan',activity='study',
    intro='Давай найдём время позаниматься вместе? Мне хотелось бы повторить пройденное в спокойной обстановке.',
    objective='Позанимайтесь вместе в согласованное время.',
    success='С тобой учиться гораздо приятнее. До следующего занятия!',
    unavailable='Похоже, сегодня не получится найти свободное время.',
    outcome={kind='meet_done',npc='lh_study_friend'}},
  {id='lh_walk_together',title='Прогулка после уроков',giver='lh_walk_friend',kind='meeting_plan',activity='walk',
    intro='После уроков хочется немного пройтись. Если у тебя найдётся время, встретимся и прогуляемся.',
    objective='Прогуляйтесь вместе в согласованное время.',
    success='Спасибо за компанию. Надо как-нибудь повторить.',
    unavailable='Сегодня, кажется, наши расписания не совпадают.',
    outcome={kind='meet_done',npc='lh_walk_friend'}},
  {id='lh_flight_practice',title='Ветер над долиной',giver='lh_flight_instructor',kind='broom_course',course='lh_valley_course',
    intro='Посмотрим, как ты управляешь метлой. Начинай у стартового ориентира и пройди все точки по порядку.',
    objective='Взлетите у старта и пройдите лётную трассу.',
    success='Неплохой полёт. Продолжай тренироваться.',
    unavailable='Сейчас не удаётся подтвердить старт и маршрут.',
    outcome={kind='broom_race'}}
}
function P.bindings()
  local commands,conditions={},{}
  for _,q in ipairs(P.quests) do
    commands[#commands+1]={authored=true,linked=true,mission=q.id,step='request',request=q.id..'_request',result=q.id..'_result',kind=q.kind,npc=q.giver,subject=q.subject,activity=q.activity,course=q.course}
    local c={authored=true,linked=true,link_kind=q.kind,mission=q.id,step='work'}
    for k,v in pairs(q.outcome) do c[k]=v end
    conditions[#conditions+1]=c
  end
  return commands,conditions
end
return P
