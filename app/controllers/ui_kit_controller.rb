class UiKitController < ApplicationController
  allow_unauthenticated_access

  def show
    @room_code = "482731"
    @quiz_title = "Вокруг света"
    @question = "Какой город является столицей Финляндии?"
    @options = %w[Осло Хельсинки Копенгаген Стокгольм]
    @correct_option = 1
    @players = [
      { name: "Лера", points: 3420, earned: 750, place: 1 },
      { name: "Даня", points: 3010, earned: 620, place: 2 },
      { name: "Саша", points: 2670, earned: 0, place: 3 }
    ]
  end
end
