class MapsController < ApplicationController
  def index
    @shops = Shop.ranked_for_map
    @genres = Genre.order(:id)
  end
end
