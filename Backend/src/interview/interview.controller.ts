/* eslint-disable */
import { Body, Controller, Post } from '@nestjs/common';
import { InterviewAIService } from './interview-ai.service';
import { InterviewAnswerDto } from './dto/interview-answer.dto';
import { SkipCSRF } from '../shared/guards/csrf.guard';

@Controller('interview')
export class InterviewController {
  constructor(private readonly interviewAI: InterviewAIService) {}

  @Post('feedback')
  @SkipCSRF()
  async getFeedback(@Body() dto: InterviewAnswerDto) {
    return this.interviewAI.getFeedback(dto);
  }
}
