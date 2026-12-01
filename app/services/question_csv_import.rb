require "csv"

class QuestionCsvImport
  class InvalidFile < StandardError; end

  HEADERS = %w[question seconds option_1 option_2 option_3 option_4 correct_option].freeze
  MAX_FILE_SIZE = 1.megabyte
  MAX_TIME_LIMIT = (2**63) - 1

  def self.example
    "\uFEFF" + CSV.generate(row_sep: "\r\n") do |csv|
      csv << HEADERS
      csv << ["Столица Финляндии?", 20, "Хельсинки", "Стокгольм", nil, nil, 1]
      csv << ["Столица Норвегии?", 15, "Стокгольм", "Осло", "Копенгаген", nil, 2]
    end
  end

  def initialize(upload)
    @upload = upload
  end

  def questions
    line_number = 1
    csv = csv_reader
    headers = csv.shift&.map { |header| header.to_s.strip }
    unless headers == HEADERS
      raise InvalidFile, "Строка 1. Используй заголовки столбцов из образца CSV."
    end

    line_number += csv.line.count("\n")
    questions = []
    while (row = csv.shift)
      fields = row.map { |field| field.to_s.strip }
      questions << question_fields(fields, line_number) unless fields.all?(&:empty?)
      line_number += csv.line.count("\n")
    end
    raise InvalidFile, "Добавь в CSV хотя бы один вопрос после заголовков." if questions.empty?

    questions
  rescue CSV::MalformedCSVError
    raise InvalidFile, "Строка #{line_number}. Проверь разделители столбцов и кавычки."
  end

  private

  def csv_reader
    raise InvalidFile, "Выбери CSV-файл для импорта." unless @upload

    data = @upload.read(MAX_FILE_SIZE + 1).to_s.force_encoding(Encoding::UTF_8)
    raise InvalidFile, "Выбери CSV-файл размером до 1 МБ." if data.bytesize > MAX_FILE_SIZE
    raise InvalidFile, "Сохрани файл CSV в кодировке UTF-8." unless data.valid_encoding? && !data.include?("\0")

    data = data.delete_prefix("\uFEFF").gsub(/\r\n?/, "\n")
    header_line = data.each_line.first.to_s
    CSV.new(data, col_sep: header_line.include?(";") ? ";" : ",", row_sep: "\n")
  end

  def question_fields(fields, line_number)
    if fields.size != HEADERS.size
      raise InvalidFile, "Строка #{line_number}. Заполни семь столбцов по образцу CSV."
    end

    text, seconds = fields
    raise InvalidFile, "Строка #{line_number}. Введи текст вопроса." if text.empty?

    unless seconds.match?(/\A[0-9]{1,19}\z/) && seconds.to_i.between?(1, MAX_TIME_LIMIT)
      raise InvalidFile, "Строка #{line_number}. Время ответа должно быть целым числом больше нуля."
    end

    options = fields[2, 4].each_with_index.filter_map do |option, index|
      [index.to_s, { text: option }] unless option.empty?
    end.to_h
    raise InvalidFile, "Строка #{line_number}. Добавь от двух до четырёх вариантов ответа." if options.size < 2

    correct_option = fields.last
    correct_key = (correct_option.to_i - 1).to_s if correct_option.match?(/\A[1-4]\z/)
    unless options.key?(correct_key)
      raise InvalidFile, "Строка #{line_number}. Укажи номер заполненного правильного варианта от 1 до 4."
    end

    { text:, time_limit_seconds: seconds.to_i, options:, correct_option: correct_key }
  end
end
