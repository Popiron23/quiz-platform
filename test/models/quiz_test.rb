require "test_helper"

class QuizTest < ActiveSupport::TestCase
  test "a quiz is ready only when every question has two choices and one correct answer" do
    quiz = quizzes(:draft)
    assert_not quiz.ready_to_play?

    question = quiz.questions.create!(text: "Столица Исландии?", position: 1)
    correct = question.answer_options.create!(text: "Рейкьявик", position: 1)
    assert_not quiz.ready_to_play?

    question.answer_options.create!(text: "Дублин", position: 2)
    assert_not quiz.ready_to_play?

    correct.update!(correct: true)
    assert quiz.ready_to_play?

    quiz.questions.create!(text: "Ещё один вопрос", position: 2)
    assert_not quiz.ready_to_play?
  end

  test "questions and answer options are listed by their configured position" do
    quiz = quizzes(:draft)
    second = quiz.questions.create!(text: "Второй вопрос", position: 2)
    first = quiz.questions.create!(text: "Первый вопрос", position: 1)
    later_option = first.answer_options.create!(text: "Второй вариант", position: 2)
    earlier_option = first.answer_options.create!(text: "Первый вариант", position: 1, correct: true)

    assert_equal [first, second], quiz.questions.reload.to_a
    assert_equal [earlier_option, later_option], first.answer_options.reload.to_a
  end

  test "a second correct option for the same question is rejected" do
    question = questions(:finland)
    duplicate = question.answer_options.build(text: "Осло", position: 3, correct: true)

    assert_not duplicate.valid?
    assert duplicate.errors.of_kind?(:correct, :taken)
    assert_no_difference -> { question.answer_options.count } do
      assert_raises(ActiveRecord::RecordNotUnique) { duplicate.save!(validate: false) }
    end
  end
end
