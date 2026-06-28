import { Request, Response } from 'express';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import prisma from '../prisma';

export const register = async (req: Request, res: Response): Promise<void> => {
  try {
    const { email, password, full_name, phone } = req.body;

    const existingUser = await prisma.user.findUnique({ where: { email } });
    if (existingUser) {
      res.status(400).json({ error: 'Email already registered' });
      return;
    }

    const password_hash = await bcrypt.hash(password, 10);

    const user = await prisma.user.create({
      data: { email, password_hash, full_name, phone },
    });

    // Create a mock OTP
    const otp = '123456';
    await prisma.otpCode.create({
      data: {
        user_id: user.id,
        otp_code: otp,
        type: 'EMAIL_VERIFY',
        expires_at: new Date(Date.now() + 10 * 60 * 1000),
      },
    });

    res.status(201).json({ message: 'User registered. OTP sent.', otp_hint: otp, user_id: user.id });
  } catch (error: any) {
    console.error(error);
    res.status(500).json({ error: 'Server error', details: error.message });
  }
};

export const verifyEmail = async (req: Request, res: Response): Promise<void> => {
  try {
    const { user_id, otp_code } = req.body;

    const otp = await prisma.otpCode.findFirst({
      where: { user_id: Number(user_id), otp_code, is_used: false, type: 'EMAIL_VERIFY' },
    });

    if (!otp || otp.expires_at < new Date()) {
      res.status(400).json({ error: 'Invalid or expired OTP' });
      return;
    }

    await prisma.otpCode.update({ where: { id: otp.id }, data: { is_used: true } });
    await prisma.user.update({ where: { id: Number(user_id) }, data: { is_email_verified: true } });

    res.status(200).json({ message: 'Email verified successfully' });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
};

export const login = async (req: Request, res: Response): Promise<void> => {
  try {
    const { email, password } = req.body;

    const user = await prisma.user.findUnique({ where: { email } });
    if (!user) {
      res.status(401).json({ error: 'Invalid credentials' });
      return;
    }

    const isMatch = await bcrypt.compare(password, user.password_hash);
    if (!isMatch) {
      res.status(401).json({ error: 'Invalid credentials' });
      return;
    }

    const token = jwt.sign(
      { id: user.id, email: user.email, role: user.role },
      process.env.JWT_SECRET || 'secret',
      { expiresIn: '7d' }
    );

    res.status(200).json({ token, user: { id: user.id, email: user.email, full_name: user.full_name, role: user.role } });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
};
