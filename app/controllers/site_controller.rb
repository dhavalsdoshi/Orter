class SiteController < ApplicationController
  layout 'site'

  def tnc
    render :tnc
  end

  def developers
    render :developers
  end
end
