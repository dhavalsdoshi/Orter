class SiteController< ApplicationController
    def tnc
        render :tnc
    end

    def developers
        render :developers, :layout => false
    end
end
