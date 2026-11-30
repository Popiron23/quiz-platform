class UiKitController < ApplicationController
  allow_unauthenticated_access

  def show
    @room_code = "482731"
    @quiz_title = "Вокруг света"
    @question = "Какой город является столицей Финляндии?"
    @options = %w[Осло Хельсинки Копенгаген Стокгольм]
    @correct_option = 1
    @players = [
      { name: "Лера", score: 3420, earned: 750 },
      { name: "Даня", score: 3010, earned: 620 },
      { name: "Саша", score: 2670, earned: 0 }
    ]
  end
end
