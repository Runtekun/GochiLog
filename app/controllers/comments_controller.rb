class CommentsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_review

  def create
    @comment = @review.comments.build(comment_params)
    @comment.user = current_user
    return if @comment.save # 成功したら create.turbo_stream.erb で一覧に足す

    # 保存できなかったら一覧には足さず、入力欄だけエラーつきで出し直す
    render turbo_stream: turbo_stream.replace("comment_form", partial: "comments/form",
                                                              locals: { review: @review, comment: @comment }),
           status: :unprocessable_entity
  end

  def destroy
    @comment = @review.comments.find_by(id: params[:id])
    return head :not_found if @comment.nil?
    return head :forbidden unless @comment.user == current_user

    @comment.destroy
  end

  private

  def set_review
    @review = Review.find_by(id: params[:review_id])
    redirect_to reviews_path, alert: "このレビューは削除されました" if @review.nil?
  end

  def comment_params
    params.require(:comment).permit(:body)
  end
end
