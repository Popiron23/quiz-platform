require "test_helper"
require "csv"
require "stringio"

class QuestionCsvImportTest < ActionDispatch::IntegrationTest
  setup do
    post session_path, params: { email_address: users(:host).email_address, password: "TestHost2026" }
    assert_redirected_to quizzes_path
  end

  test "the downloaded example fills the editor and an edited quiz can be played" do
    get new_quiz_path
    assert_dom "form[action='#{quizzes_path}'][enctype='multipart/form-data'] button[name='import_questions'][value='1'][formnovalidate]",
      "Добавить из CSV"
    assert_dom "a[href='#{questions_csv_example_quizzes_path}']", "Скачать образец CSV"

    get questions_csv_example_quizzes_path
    assert_response :success
    assert_equal "text/csv", response.media_type
    assert_match(/attachment.*quiz-questions.csv/, response.headers.fetch("Content-Disposition"))
    example = response.body

    assert_no_difference ["Quiz.count", "Question.count", "AnswerOption.count"] do
      post quizzes_path, params: { import_questions: "1", quiz: { title: "Столицы из таблицы", questions: {
        "0" => { text: "", time_limit_seconds: "", options: { "0" => { text: "" }, "1" => { text: "" } } }
      } }, questions_csv: uploaded_csv(example) }
    end
    assert_response :success
    assert_dom "#quiz_title[value='Столицы из таблицы']"
    assert_dom ".quiz-editor-questions > section", count: 2
    assert_dom "#quiz-question-0-text", "Столица Финляндии?"
    assert_dom "#quiz-question-1-text", "Столица Норвегии?"
    assert_dom "#quiz-question-1-option-1-correct[checked]"

    assert_difference "Quiz.count", 1 do
      post quizzes_path, params: { quiz: { title: "Столицы из таблицы", questions: {
        "0" => { text: "Как называется столица Финляндии?", time_limit_seconds: "20", correct_option: "0",
          options: { "0" => { text: "Хельсинки" }, "1" => { text: "Стокгольм" } } },
        "1" => { text: "Столица Норвегии?", time_limit_seconds: "15", correct_option: "1",
          options: { "0" => { text: "Стокгольм" }, "1" => { text: "Осло" }, "2" => { text: "Копенгаген" } } }
      } } }
    end
    quiz = users(:host).quizzes.find_by!(title: "Столицы из таблицы")
    assert_redirected_to quiz_path(quiz)
    assert_equal "Осло", quiz.questions.last.answer_options.find_by!(correct: true).text

    post quiz_rooms_path(quiz)
    room = quiz.rooms.sole
    assert_redirected_to room_path(room)
    room.players.create!(name: "Лера", ready: true)
    post advance_room_path(room)
    follow_redirect!
    assert_dom "#host_game h2", "Как называется столица Финляндии?"
    assert_equal "Хельсинки", room.current_round.correct_option.text
  end

  test "an error after a multiline row rejects the entire file and keeps fields from the editor" do
    csv = CSV.generate do |file|
      file << QuestionCsvImport::HEADERS
      file << ["Первый вопрос,\nна двух строках?", 20, "А", "Б", nil, nil, 1]
      file << []
      file << ["Второй вопрос?", 0, "А", "Б", nil, nil, 2]
    end
    draft = { title: "Мой черновик", questions: {
      "5" => { text: "Вопрос до импорта", time_limit_seconds: "2.5", correct_option: "3",
        options: { "0" => { text: "Первый" }, "3" => { text: "Второй" } } }
    } }

    assert_no_difference ["Quiz.count", "Question.count", "AnswerOption.count"] do
      post quizzes_path, params: { import_questions: "1", quiz: draft, questions_csv: uploaded_csv(csv) }
    end

    assert_response :unprocessable_content
    assert_dom "[role='alert']", "Строка 5. Время ответа должно быть целым числом больше нуля."
    assert_dom ".quiz-editor-questions > section", count: 1
    assert_dom "#quiz_title[value='Мой черновик']"
    assert_dom "#quiz-question-0-text", "Вопрос до импорта"
    assert_dom "#quiz-question-0-time[value='2.5']"
    assert_dom "#quiz-question-0-option-1[value='Второй']"
    assert_dom "#quiz-question-0-option-1-correct[checked]"
  end

  test "a spreadsheet with a UTF-8 BOM and semicolons appends questions to the draft" do
    csv = "\uFEFF" + CSV.generate(col_sep: ";", row_sep: "\r\n") do |file|
      file << QuestionCsvImport::HEADERS
      file << ["Город; столица Франции?", 20, "Берлин", "Рим", nil, "Париж", 4]
    end
    draft = { title: "Заготовка", questions: {
      "1" => { text: "Какой сегодня день?", options: { "0" => { text: "Понедельник" }, "1" => { text: "Вторник" } } }
    } }

    post quizzes_path, params: { import_questions: "1", quiz: draft, questions_csv: uploaded_csv(csv) }

    assert_response :success
    assert_dom "#quiz-question-0-text", "Какой сегодня день?"
    assert_dom "#quiz-question-1-text", "Город; столица Франции?"
    assert_dom "#quiz-question-1-option-2[value='Париж']"
    assert_dom "#quiz-question-1-option-2-correct[checked]"
  end

  test "a file with mixed line endings imports every question" do
    lines = QuestionCsvImport.example.lines
    lines[2] = lines[2].chomp + "\n"
    lines << "Столица Италии?,15,Рим,Осло,Париж,Лондон,1\r\n"

    post quizzes_path, params: { import_questions: "1", quiz: { title: "Столицы" }, questions_csv: uploaded_csv(lines.join) }

    assert_response :success
    assert_dom ".quiz-editor-questions > section", count: 3
    assert_dom "#quiz-question-1-text", "Столица Норвегии?"
    assert_dom "#quiz-question-2-text", "Столица Италии?"
  end

  test "bad headers, malformed quoting and empty correct options produce file errors" do
    headers = QuestionCsvImport::HEADERS.join(",")
    bad_files = {
      "question,,option_1,option_2,option_3,option_4,correct_option\n" => /Строка 1.*заголовки/,
      "#{headers}\n\"Вопрос без закрывающей кавычки\n" => /Строка 2.*кавычки/,
      "#{headers}\nВопрос,20,А,Б,,,3\n" => /Строка 2.*заполненного правильного варианта/,
      "\xFF".b => /UTF-8/
    }

    bad_files.each do |csv, message|
      post quizzes_path, params: { import_questions: "1", quiz: { title: "Черновик" }, questions_csv: uploaded_csv(csv) }
      assert_response :unprocessable_content
      assert_dom "[role='alert']", message
    end
  end

  private

  def uploaded_csv(content)
    Rack::Test::UploadedFile.new(StringIO.new(content.b), "text/csv", original_filename: "questions.csv")
  end
end
