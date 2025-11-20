/* eslint-disable */
import { Injectable, Logger } from '@nestjs/common';
import { HttpService } from '@nestjs/axios';
import { firstValueFrom } from 'rxjs';
import { InterviewAnswerDto } from './dto/interview-answer.dto';

@Injectable()
export class InterviewAIService {
  private readonly logger = new Logger(InterviewAIService.name);

  constructor(private readonly http: HttpService) { }

  async getFeedback(dto: InterviewAnswerDto) {
    const lang = dto.language ?? 'en';

    const systemPrompt =
      lang === 'es'
        ? 'Eres un entrevistador técnico amable. Evalúa brevemente esta respuesta de entrevista, di si es clara, natural y profesional, y sugiere 2-3 mejoras concretas. Responde en español.'
        : 'You are a friendly technical interviewer. Briefly evaluate this interview answer, say if it is clear, natural and professional, and suggest 2-3 concrete improvements. Answer in English.';

    const userPrompt = `
${systemPrompt}

Question:
${dto.question}

Candidate answer:
${dto.answer}
`;

    try {
      const response$ = this.http.post('http://localhost:11434/api/generate', {
        model: 'llama3.1',
        prompt: userPrompt,
        stream: false,
      });

      const { data } = await firstValueFrom(response$);

      const feedback: string = data?.response ?? 'No feedback generated.';

      return {
        success: true,
        data: { feedback },
      };
    } catch (e) {
      this.logger.error('Error calling Ollama', e);
      return {
        success: false,
        message: 'Error generating feedback',
      };
    }
  }
}
