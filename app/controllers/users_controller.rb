class UsersController < ApplicationController
  layout 'site'

  def retros
    @user = current_user
    @retros = @user.retros
  end
end
