class QuizzesController < ApplicationController
  def index
    @quizzes = Current.user.quizzes.includes(:questions).order(created_at: :desc, id: :desc)
  end

  def show
    @quiz = Current.user.quizzes.includes(questions: :answer_options).find(params[:id])
    @open_rooms = @quiz.rooms.open.order(created_at: :desc, id: :desc)
  end

  def new
    @quiz = Current.user.quizzes.build
    prepare_editor
  end

  def create
    return import_questions if params[:import_questions] == "1"

    attributes = quiz_params
    @quiz = Current.user.quizzes.build(title: attributes[:title])
    build_questions(attributes[:questions])

    if @quiz.save(context: :editor)
      redirect_to @quiz, notice: "Квиз сохранён.", status: :see_other
    else
      prepare_editor
      render :new, status: :unprocessable_content
    end
  end

  def questions_csv_example
    send_data QuestionCsvImport.example, filename: "quiz-questions.csv", type: "text/csv; charset=utf-8"
  end

  private

  def import_questions
    attributes = quiz_params
    questions = indexed_fields(attributes[:questions]).values
    upload = params[:questions_csv]
    upload = nil unless upload.is_a?(ActionDispatch::Http::UploadedFile)
    @quiz = Current.user.quizzes.build(title: attributes[:title])

    begin
      imported = QuestionCsvImport.new(upload).questions
      questions = questions.reject { |fields| blank_question?(fields) } + imported
      @imported_question_count = imported.size
    rescue QuestionCsvImport::InvalidFile => error
      @import_error = error.message
    end

    build_questions(questions)
    prepare_editor
    render :new, status: @import_error ? :unprocessable_content : :ok
  end

  def quiz_params
    params.expect(quiz: [:title, questions: [[:text, :time_limit_seconds, :correct_option, options: [[:text]]]]]).to_h
  end

  def build_questions(questions)
    indexed_fields(questions).each_value.with_index(1) do |fields, position|
      question = @quiz.questions.build(text: fields[:text], time_limit_seconds: fields[:time_limit_seconds], position:)
      indexed_fields(fields[:options]).each_pair.with_index(1) do |(key, option), option_position|
        question.answer_options.build(text: option[:text], position: option_position,
          correct: key.to_s == fields[:correct_option].to_s)
      end
    end
  end

  def indexed_fields(fields)
    return fields.each_with_index.to_h { |record, index| [index.to_s, record] } if fields.is_a?(Array)

    fields || {}
  end

  def blank_question?(fields)
    fields.values_at(:text, :time_limit_seconds, :correct_option).all?(&:blank?) &&
      indexed_fields(fields[:options]).values.all? { |option| option[:text].blank? }
  end

  def prepare_editor
    @quiz.questions.build if @quiz.questions.empty?
    @quiz.questions.each do |question|
      question.answer_options.build while question.answer_options.size < 2
    end

    @blank_question = Question.new
    2.times { @blank_question.answer_options.build }
  end
end
